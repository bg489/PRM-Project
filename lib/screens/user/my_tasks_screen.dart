import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/mock_tasks.dart';
import '../../data/mock_users.dart';
import '../../data/mock_workspaces.dart';
import '../../services/app_data_service.dart';
import '../../services/app_realtime_service.dart';
import '../../utils/app_notification_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/search_utils.dart';
import '../task/task_detail_screen.dart';
import 'user_approval_requests_screen.dart';

class MyTasksScreen extends StatefulWidget {
  final MockUser user;

  const MyTasksScreen({super.key, required this.user});

  @override
  State<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends State<MyTasksScreen> {
  List<MockTask> myTasks = const [];
  List<MockWorkspace> workspaces = const [];
  List<MockProject> projects = const [];
  Map<String, List<String>> projectStatuses = const {};
  final TextEditingController taskSearchController = TextEditingController();
  String selectedWorkspace = 'all';
  String selectedProject = 'all';
  String selectedStatus = 'all';
  String selectedPriority = 'all';
  String selectedChecklistCount = 'all';
  String selectedCommentCount = 'all';
  String selectedTaskSort = 'az';
  bool isLoading = true;
  StreamSubscription<RealtimeEvent>? realtimeSubscription;

  @override
  void initState() {
    super.initState();
    loadMyTasks();
    realtimeSubscription = appRealtimeService.events.listen((event) {
      if (event.type == 'notification.created' &&
          event.data['type'] == 'TASK_ASSIGNED') {
        unawaited(loadMyTasks());
      }
    });
  }

  Future<void> loadMyTasks() async {
    try {
      final fetchedTasks = await AppDataService.fetchTasks(
        assigneeId: widget.user.id,
      );
      final fetchedProjectStatuses = await _fetchProjectStatuses(fetchedTasks);
      var fetchedWorkspaces = workspaces;
      var fetchedProjects = projects;
      try {
        fetchedWorkspaces = await AppDataService.fetchWorkspaces();
        fetchedProjects = await AppDataService.fetchProjects();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        workspaces = fetchedWorkspaces;
        projects = fetchedProjects;
        myTasks = fetchedTasks;
        projectStatuses = fetchedProjectStatuses;
        if (selectedStatus != 'all' &&
            !availableStatusFilters.contains(selectedStatus)) {
          selectedStatus = 'all';
        }
        isLoading = false;
      });
      for (final task in fetchedTasks) {
        await AppNotificationService.scheduleTaskDeadlineReminder(task);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        workspaces = const [];
        projects = const [];
        myTasks = const [];
        projectStatuses = const {};
        isLoading = false;
      });
    }
  }

  Future<Map<String, List<String>>> _fetchProjectStatuses(
    List<MockTask> tasks,
  ) async {
    final projectIds = tasks
        .map((task) => task.projectId)
        .where((projectId) => projectId.isNotEmpty)
        .toSet();
    final entries = await Future.wait(
      projectIds.map((projectId) async {
        try {
          final lists = await AppDataService.fetchTaskLists(projectId);
          final statuses = <String>{};
          for (final list in lists) {
            final name = list.name.trim();
            if (name.isNotEmpty) statuses.add(name);
          }
          return MapEntry(projectId, statuses.toList());
        } catch (_) {
          return MapEntry(projectId, <String>[]);
        }
      }),
    );
    return Map<String, List<String>>.fromEntries(entries);
  }

  List<String> statusOptionsForTask(MockTask task) {
    final configuredStatuses = projectStatuses[task.projectId] ?? const [];
    final statuses = <String>{};
    if (configuredStatuses.isEmpty) statuses.addAll(kanbanColumns);
    statuses.addAll(configuredStatuses);
    final currentStatus = task.status;
    if (currentStatus.trim().isNotEmpty) statuses.add(currentStatus);
    return statuses.toList();
  }

  List<String> get availableStatusFilters {
    final statuses = <String>{};
    for (final task in myTasks) {
      statuses.addAll(statusOptionsForTask(task));
    }
    return statuses.toList();
  }

  List<MockTask> get filteredTasks {
    final result = myTasks.where((task) {
      final projectIndex = projects.indexWhere(
        (project) => project.id == task.projectId,
      );
      final project = projectIndex == -1 ? null : projects[projectIndex];
      final workspaceOk =
          selectedWorkspace == 'all' ||
          project?.workspaceId == selectedWorkspace;
      final projectOk =
          selectedProject == 'all' || task.projectId == selectedProject;
      final statusOk = selectedStatus == 'all' || task.status == selectedStatus;
      final priorityOk =
          selectedPriority == 'all' || task.priority == selectedPriority;
      final search = normalizeSearchText(taskSearchController.text);
      final projectName = normalizeSearchText(project?.name ?? '');
      final workspaceName = project == null
          ? ''
          : normalizeSearchText(getWorkspaceName(project.workspaceId));
      final searchOk =
          search.isEmpty ||
          normalizeSearchText(task.title).contains(search) ||
          normalizeSearchText(task.description).contains(search) ||
          projectName.contains(search) ||
          workspaceName.contains(search);
      final checklistOk = switch (selectedChecklistCount) {
        'none' => task.checklistTotal == 0,
        '1-5' => task.checklistTotal >= 1 && task.checklistTotal <= 5,
        '6+' => task.checklistTotal >= 6,
        _ => true,
      };
      final commentOk = switch (selectedCommentCount) {
        'none' => task.commentCount == 0,
        '1-3' => task.commentCount >= 1 && task.commentCount <= 3,
        '4+' => task.commentCount >= 4,
        _ => true,
      };
      return workspaceOk &&
          projectOk &&
          statusOk &&
          priorityOk &&
          searchOk &&
          checklistOk &&
          commentOk;
    }).toList();

    result.sort((first, second) {
      return switch (selectedTaskSort) {
        'za' => normalizeSearchText(
          second.title,
        ).compareTo(normalizeSearchText(first.title)),
        'checklistAsc' => first.checklistTotal.compareTo(second.checklistTotal),
        'checklistDesc' => second.checklistTotal.compareTo(
          first.checklistTotal,
        ),
        'commentsAsc' => first.commentCount.compareTo(second.commentCount),
        'commentsDesc' => second.commentCount.compareTo(first.commentCount),
        _ => normalizeSearchText(
          first.title,
        ).compareTo(normalizeSearchText(second.title)),
      };
    });

    return result;
  }

  List<MockProject> get workspaceProjects {
    if (selectedWorkspace == 'all') return projects;
    return projects
        .where((project) => project.workspaceId == selectedWorkspace)
        .toList();
  }

  String getWorkspaceName(String workspaceId) {
    try {
      return workspaces
          .firstWhere((workspace) => workspace.id == workspaceId)
          .name;
    } catch (_) {
      return '';
    }
  }

  int get completedTasks {
    return myTasks.where((task) => task.status == 'Đã xong').length;
  }

  Future<void> updateTaskStatus(MockTask task, String newStatus) async {
    final previousTasks = List<MockTask>.from(myTasks);
    setState(() {
      myTasks = myTasks.map((item) {
        return item.id == task.id ? item.copyWith(status: newStatus) : item;
      }).toList();
    });

    try {
      final updatedTask = await AppDataService.updateTaskStatus(
        taskId: task.id,
        status: newStatus,
      );
      if (!mounted) return;
      setState(() {
        myTasks = myTasks.map((item) {
          return item.id == updatedTask.id ? updatedTask : item;
        }).toList();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        myTasks = previousTasks;
      });
      showMessage('Không thể cập nhật trạng thái: $error');
    }
  }

  @override
  void dispose() {
    realtimeSubscription?.cancel();
    taskSearchController.dispose();
    super.dispose();
  }

  Future<void> openTaskDetail(MockTask task) async {
    final projectIndex = projects.indexWhere(
      (project) => project.id == task.projectId,
    );
    final workspaceId = projectIndex == -1
        ? null
        : projects[projectIndex].workspaceId;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(
          task: task,
          currentUser: widget.user,
          workspaceId: workspaceId,
        ),
      ),
    );
    if (!mounted) return;
    await loadMyTasks();
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final visibleTasks = filteredTasks;

    return Scaffold(
      appBar: AppBar(
        title: Text('My Tasks · ${widget.user.fullName}'),
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => UserApprovalRequestsScreen(user: widget.user),
                ),
              );
            },
            icon: const Icon(Icons.fact_check_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadMyTasks,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _StatsCard(
              totalTasks: myTasks.length,
              completedTasks: completedTasks,
              highPriorityTasks: myTasks
                  .where((task) => task.priority == 'High')
                  .length,
            ),
            const SizedBox(height: 16),
            _FilterCard(
              workspaces: workspaces,
              projects: workspaceProjects,
              statuses: availableStatusFilters,
              taskSearchController: taskSearchController,
              selectedWorkspace: selectedWorkspace,
              selectedProject: selectedProject,
              selectedStatus: selectedStatus,
              selectedPriority: selectedPriority,
              selectedChecklistCount: selectedChecklistCount,
              selectedCommentCount: selectedCommentCount,
              selectedTaskSort: selectedTaskSort,
              onWorkspaceChanged: (value) {
                setState(() {
                  selectedWorkspace = value;
                  if (!workspaceProjects.any(
                    (project) => project.id == selectedProject,
                  )) {
                    selectedProject = 'all';
                  }
                });
              },
              onProjectChanged: (value) {
                setState(() {
                  selectedProject = value;
                });
              },
              onStatusChanged: (value) {
                setState(() {
                  selectedStatus = value;
                });
              },
              onPriorityChanged: (value) {
                setState(() {
                  selectedPriority = value;
                });
              },
              onChecklistCountChanged: (value) {
                setState(() {
                  selectedChecklistCount = value;
                });
              },
              onCommentCountChanged: (value) {
                setState(() {
                  selectedCommentCount = value;
                });
              },
              onSortChanged: (value) {
                setState(() {
                  selectedTaskSort = value;
                });
              },
              onSearchChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Task của tôi',
                    style: TextStyle(
                      color: context.appTextColor,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  '${visibleTasks.length} task',
                  style: const TextStyle(
                    color: Color(0xFF4338CA),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (visibleTasks.isEmpty)
              const _EmptyState()
            else
              ...visibleTasks.map((task) {
                return _TaskTile(
                  task: task,
                  statusOptions: statusOptionsForTask(task),
                  onTap: () => openTaskDetail(task),
                  onStatusChanged: (status) => updateTaskStatus(task, status),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  final int totalTasks;
  final int completedTasks;
  final int highPriorityTasks;

  const _StatsCard({
    required this.totalTasks,
    required this.completedTasks,
    required this.highPriorityTasks,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(context),
      child: Row(
        children: [
          _StatItem(label: 'Tổng', value: totalTasks),
          _StatItem(label: 'Đã xong', value: completedTasks),
          _StatItem(label: 'Ưu tiên cao', value: highPriorityTasks),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final int value;

  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            '$value',
            style: TextStyle(
              color: context.appTextColor,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: context.appMutedTextColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterCard extends StatelessWidget {
  final List<MockWorkspace> workspaces;
  final List<MockProject> projects;
  final List<String> statuses;
  final TextEditingController taskSearchController;
  final String selectedWorkspace;
  final String selectedProject;
  final String selectedStatus;
  final String selectedPriority;
  final String selectedChecklistCount;
  final String selectedCommentCount;
  final String selectedTaskSort;
  final ValueChanged<String> onWorkspaceChanged;
  final ValueChanged<String> onProjectChanged;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onPriorityChanged;
  final ValueChanged<String> onChecklistCountChanged;
  final ValueChanged<String> onCommentCountChanged;
  final ValueChanged<String> onSortChanged;
  final ValueChanged<String> onSearchChanged;

  const _FilterCard({
    required this.workspaces,
    required this.projects,
    required this.statuses,
    required this.taskSearchController,
    required this.selectedWorkspace,
    required this.selectedProject,
    required this.selectedStatus,
    required this.selectedPriority,
    required this.selectedChecklistCount,
    required this.selectedCommentCount,
    required this.selectedTaskSort,
    required this.onWorkspaceChanged,
    required this.onProjectChanged,
    required this.onStatusChanged,
    required this.onPriorityChanged,
    required this.onChecklistCountChanged,
    required this.onCommentCountChanged,
    required this.onSortChanged,
    required this.onSearchChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(context),
      child: Column(
        children: [
          DropdownButtonFormField<String>(
            key: ValueKey('my-tasks-workspace-$selectedWorkspace'),
            initialValue: selectedWorkspace,
            isExpanded: true,
            decoration: _inputDecoration('Workspace'),
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('Tất cả workspace'),
              ),
              ...workspaces.map((workspace) {
                return DropdownMenuItem(
                  value: workspace.id,
                  child: Text(workspace.name),
                );
              }),
            ],
            onChanged: (value) {
              if (value != null) onWorkspaceChanged(value);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('my-tasks-project-$selectedProject'),
            initialValue: selectedProject,
            isExpanded: true,
            decoration: _inputDecoration('Project'),
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('Tất cả project'),
              ),
              ...projects.map((project) {
                return DropdownMenuItem(
                  value: project.id,
                  child: Text(project.name),
                );
              }),
            ],
            onChanged: (value) {
              if (value != null) onProjectChanged(value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: taskSearchController,
            onChanged: onSearchChanged,
            decoration: _inputDecoration(
              'Tìm task, project hoặc workspace',
            ).copyWith(prefixIcon: const Icon(Icons.search_rounded)),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('my-tasks-status-$selectedStatus'),
            initialValue: selectedStatus,
            isExpanded: true,
            decoration: _inputDecoration('Trạng thái'),
            items: [
              const DropdownMenuItem(value: 'all', child: Text('Tất cả')),
              ...statuses.map((status) {
                return DropdownMenuItem(value: status, child: Text(status));
              }),
            ],
            onChanged: (value) {
              if (value != null) onStatusChanged(value);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('my-tasks-priority-$selectedPriority'),
            initialValue: selectedPriority,
            isExpanded: true,
            decoration: _inputDecoration('Priority'),
            items: const [
              DropdownMenuItem(value: 'all', child: Text('Tất cả')),
              DropdownMenuItem(value: 'High', child: Text('Cao')),
              DropdownMenuItem(value: 'Medium', child: Text('Trung bình')),
              DropdownMenuItem(value: 'Low', child: Text('Thấp')),
            ],
            onChanged: (value) {
              if (value != null) onPriorityChanged(value);
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('my-tasks-checklist-$selectedChecklistCount'),
                  initialValue: selectedChecklistCount,
                  isExpanded: true,
                  decoration: _inputDecoration('Checklist'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Tất cả')),
                    DropdownMenuItem(value: 'none', child: Text('0 item')),
                    DropdownMenuItem(value: '1-5', child: Text('1 - 5 item')),
                    DropdownMenuItem(value: '6+', child: Text('Từ 6 item')),
                  ],
                  onChanged: (value) {
                    if (value != null) onChecklistCountChanged(value);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('my-tasks-comments-$selectedCommentCount'),
                  initialValue: selectedCommentCount,
                  isExpanded: true,
                  decoration: _inputDecoration('Bình luận'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Tất cả')),
                    DropdownMenuItem(value: 'none', child: Text('0 comment')),
                    DropdownMenuItem(value: '1-3', child: Text('1 - 3')),
                    DropdownMenuItem(value: '4+', child: Text('Từ 4')),
                  ],
                  onChanged: (value) {
                    if (value != null) onCommentCountChanged(value);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('my-tasks-sort-$selectedTaskSort'),
            initialValue: selectedTaskSort,
            isExpanded: true,
            decoration: _inputDecoration('Sắp xếp'),
            items: const [
              DropdownMenuItem(value: 'az', child: Text('Tên A - Z')),
              DropdownMenuItem(value: 'za', child: Text('Tên Z - A')),
              DropdownMenuItem(
                value: 'checklistAsc',
                child: Text('Ít checklist trước'),
              ),
              DropdownMenuItem(
                value: 'checklistDesc',
                child: Text('Nhiều checklist trước'),
              ),
              DropdownMenuItem(
                value: 'commentsAsc',
                child: Text('Ít bình luận trước'),
              ),
              DropdownMenuItem(
                value: 'commentsDesc',
                child: Text('Nhiều bình luận trước'),
              ),
            ],
            onChanged: (value) {
              if (value != null) onSortChanged(value);
            },
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  final MockTask task;
  final List<String> statusOptions;
  final VoidCallback onTap;
  final ValueChanged<String> onStatusChanged;

  const _TaskTile({
    required this.task,
    required this.statusOptions,
    required this.onTap,
    required this.onStatusChanged,
  });

  @override
  Widget build(BuildContext context) {
    final progress = task.checklistTotal == 0
        ? 0.0
        : task.checklistDone / task.checklistTotal;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    task.title,
                    style: TextStyle(
                      color: context.appTextColor,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  task.priority,
                  style: const TextStyle(
                    color: Color(0xFF4F46E5),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              task.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.appMutedTextColor),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: progress),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey(
                'my-task-status-${task.id}-${task.status}-${statusOptions.join('|')}',
              ),
              initialValue: statusOptions.contains(task.status)
                  ? task.status
                  : null,
              decoration: const InputDecoration(labelText: 'Trạng thái'),
              items: statusOptions.map((status) {
                return DropdownMenuItem(value: status, child: Text(status));
              }).toList(),
              onChanged: (value) {
                if (value != null) onStatusChanged(value);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _cardDecoration(context),
      child: Center(
        child: Text(
          'Không có task nào phù hợp bộ lọc',
          style: TextStyle(
            color: context.appMutedTextColor,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

BoxDecoration _cardDecoration(BuildContext context) {
  return BoxDecoration(
    color: context.appSurface,
    borderRadius: BorderRadius.circular(18),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(
          alpha: context.isDarkMode ? 0.22 : 0.055,
        ),
        blurRadius: 16,
        offset: const Offset(0, 7),
      ),
    ],
  );
}
