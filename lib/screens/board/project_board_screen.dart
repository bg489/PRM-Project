import 'dart:async';

import 'package:flutter/material.dart';
import '../../data/billing_models.dart';
import '../../data/mock_tasks.dart';
import '../../data/mock_workspaces.dart';
import '../task/task_detail_screen.dart';
import '../task/create_edit_task_screen.dart';
import '../../data/mock_users.dart';
import 'board_configuration_screen.dart';
import '../approval/requirements_approval_screen.dart';
import '../../utils/app_navigation.dart';
import '../../utils/app_theme.dart';
import '../../utils/role_permissions.dart';
import '../../utils/search_utils.dart';
import '../../services/app_data_service.dart';
import '../../services/app_realtime_service.dart';
import '../billing/pricing_plan_screen.dart';

class ProjectBoardScreen extends StatefulWidget {
  final MockProject project;
  final MockUser user;

  const ProjectBoardScreen({
    super.key,
    required this.project,
    required this.user,
  });

  @override
  State<ProjectBoardScreen> createState() => _ProjectBoardScreenState();
}

class _ProjectBoardScreenState extends State<ProjectBoardScreen> {
  late List<MockTask> tasks;
  late List<String> boardColumns;
  List<TaskListConfig> boardLists = const [];
  final TextEditingController taskSearchController = TextEditingController();
  String selectedStatusFilter = 'all';
  String selectedPriorityFilter = 'all';
  String selectedChecklistCountFilter = 'all';
  String selectedCommentCountFilter = 'all';
  String selectedTaskSort = 'az';
  bool isLoading = true;
  int waitingApprovalCount = 0;
  StreamSubscription<RealtimeEvent>? realtimeSubscription;

  @override
  void initState() {
    super.initState();
    tasks = const [];
    boardColumns = List<String>.from(kanbanColumns);
    loadTasks();
    realtimeSubscription = appRealtimeService.events.listen((event) {
      if (event.type == 'notification.created' &&
          event.data['type'] == 'APPROVAL_SUBMITTED' &&
          event.data['projectId'] == widget.project.id) {
        unawaited(loadTasks());
      }
    });
  }

  Future<void> loadTasks({bool showLoading = false}) async {
    if (showLoading && mounted) {
      setState(() => isLoading = true);
    }

    try {
      final fetchedLists = await AppDataService.fetchTaskLists(
        widget.project.id,
      );
      final fetchedTasks = await AppDataService.fetchTasks(
        projectId: widget.project.id,
      );
      var approvalCount = waitingApprovalCount;
      try {
        final approvalRequests = await AppDataService.fetchApprovalRequests(
          projectId: widget.project.id,
          status: 'WAITING',
        );
        approvalCount = approvalRequests.length;
      } catch (_) {}

      if (!mounted) return;

      setState(() {
        final nextColumns = fetchedLists.isEmpty
            ? List<String>.from(kanbanColumns)
            : fetchedLists.map((list) => list.name).toList();
        tasks = fetchedTasks;
        boardColumns = nextColumns;
        boardLists = fetchedLists;
        if (selectedStatusFilter != 'all' &&
            !nextColumns.contains(selectedStatusFilter)) {
          selectedStatusFilter = 'all';
        }
        waitingApprovalCount = approvalCount;
        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        tasks = getTasksByProject(widget.project.id);
        boardColumns = List<String>.from(kanbanColumns);
        boardLists = const [];
        if (selectedStatusFilter != 'all' &&
            !boardColumns.contains(selectedStatusFilter)) {
          selectedStatusFilter = 'all';
        }
        waitingApprovalCount = 0;
        isLoading = false;
      });
    }
  }

  Future<MockWorkspace?> loadProjectWorkspace() async {
    try {
      final workspaces = await AppDataService.fetchWorkspaces();
      return workspaces.firstWhere(
        (workspace) => workspace.id == widget.project.workspaceId,
      );
    } catch (_) {
      try {
        return mockWorkspaces.firstWhere(
          (workspace) => workspace.id == widget.project.workspaceId,
        );
      } catch (_) {
        return null;
      }
    }
  }

  Future<void> openUpgradeScreen() async {
    final workspace = await loadProjectWorkspace();
    if (!mounted || workspace == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PricingPlanScreen(user: widget.user, workspace: workspace),
      ),
    );
  }

  Future<bool> ensureProjectFeature(
    bool Function(WorkspaceSubscription subscription) allowsFeature,
  ) async {
    try {
      final subscription = await AppDataService.fetchWorkspaceSubscription(
        widget.project.workspaceId,
      );
      if (allowsFeature(subscription)) return true;
    } catch (_) {
      return true;
    }

    if (!mounted) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Tính năng này không có trong gói hiện tại. Vui lòng nâng cấp gói Workspace.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await openUpgradeScreen();
    return false;
  }

  List<MockTask> get filteredTasks {
    final search = normalizeSearchText(taskSearchController.text);
    final result = tasks.where((task) {
      final matchesStatus =
          selectedStatusFilter == 'all' || task.status == selectedStatusFilter;
      final matchesPriority =
          selectedPriorityFilter == 'all' ||
          task.priority == selectedPriorityFilter;
      final matchesSearch =
          search.isEmpty ||
          normalizeSearchText(task.title).contains(search) ||
          normalizeSearchText(task.description).contains(search) ||
          normalizeSearchText(task.assigneeName).contains(search);
      final matchesChecklistCount = switch (selectedChecklistCountFilter) {
        'none' => task.checklistTotal == 0,
        '1-5' => task.checklistTotal >= 1 && task.checklistTotal <= 5,
        '6+' => task.checklistTotal >= 6,
        _ => true,
      };
      final matchesCommentCount = switch (selectedCommentCountFilter) {
        'none' => task.commentCount == 0,
        '1-3' => task.commentCount >= 1 && task.commentCount <= 3,
        '4+' => task.commentCount >= 4,
        _ => true,
      };

      return matchesStatus &&
          matchesPriority &&
          matchesSearch &&
          matchesChecklistCount &&
          matchesCommentCount;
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

  List<String> get visibleBoardColumns {
    if (selectedStatusFilter == 'all') return boardColumns;
    return boardColumns
        .where((column) => column == selectedStatusFilter)
        .toList();
  }

  Future<void> moveTaskToColumn(MockTask task, String newStatus) async {
    if (task.status == newStatus) return;

    final targetListIndex = boardLists.indexWhere(
      (list) => list.name == newStatus,
    );
    final targetList = targetListIndex == -1
        ? null
        : boardLists[targetListIndex];
    if (targetList?.isWipEnabled == true && targetList?.wipLimit != null) {
      final targetCount = tasks.where((item) {
        return item.status == newStatus && item.id != task.id;
      }).length;
      if (targetCount >= targetList!.wipLimit!) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cột “$newStatus” chỉ cho phép tối đa ${targetList.wipLimit} công việc. Hãy chuyển bớt task hoặc tăng giới hạn WIP.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    final previousTasks = List<MockTask>.from(tasks);

    setState(() {
      tasks = tasks.map((item) {
        if (item.id == task.id) {
          return item.copyWith(status: newStatus);
        }
        return item;
      }).toList();
    });

    try {
      final updatedTask = await AppDataService.updateTaskStatus(
        taskId: task.id,
        status: newStatus,
      );

      if (!mounted) return;

      setState(() {
        tasks = tasks.map((item) {
          return item.id == updatedTask.id ? updatedTask : item;
        }).toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã chuyển "${task.title}" sang "$newStatus"'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 900),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        tasks = previousTasks;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể cập nhật trạng thái: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> openTaskDetail(MockTask task) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(
          task: task,
          currentUser: widget.user,
          workspaceId: widget.project.workspaceId,
        ),
      ),
    );
    if (!mounted) return;
    await loadTasks(showLoading: true);
  }

  Future<void> openCreateTaskScreen() async {
    final newTask = await Navigator.push<MockTask>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateEditTaskScreen(
          projectId: widget.project.id,
          workspaceId: widget.project.workspaceId,
          currentUser: widget.user,
        ),
      ),
    );

    if (!mounted || newTask == null) return;

    setState(() {
      tasks = [newTask, ...tasks];
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã tạo task "${newTask.title}"'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void openCalendarScreen() {
    AppNavigation.goCalendar(
      context: context,
      user: widget.user,
      project: widget.project,
      tasks: tasks,
    );
  }

  Future<void> openAnalyticsScreen() async {
    final canOpen = await ensureProjectFeature(
      (subscription) => subscription.plan.allowAnalytics,
    );
    if (!canOpen || !mounted) return;

    AppNavigation.goAnalytics(
      context: context,
      user: widget.user,
      project: widget.project,
      tasks: tasks,
    );
  }

  void openProfileScreen() {
    AppNavigation.goProfile(
      context: context,
      user: widget.user,
      project: widget.project,
      tasks: tasks,
    );
  }

  Future<void> openBoardConfigurationScreen() async {
    final canOpen = await ensureProjectFeature(
      (subscription) => subscription.plan.allowWipLimit,
    );
    if (!canOpen || !mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            BoardConfigurationScreen(project: widget.project, tasks: tasks),
      ),
    );

    if (!mounted) return;

    await loadTasks(showLoading: true);
  }

  Future<void> openRequirementsApprovalScreen() async {
    final canOpen = await ensureProjectFeature(
      (subscription) => subscription.plan.allowRequirementApproval,
    );
    if (!canOpen || !mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RequirementsApprovalScreen(project: widget.project, tasks: tasks),
      ),
    );
    if (!mounted) return;
    await loadTasks(showLoading: true);
  }

  @override
  void dispose() {
    realtimeSubscription?.cancel();
    taskSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final totalTasks = tasks.length;
    final doneColumn = boardColumns.isEmpty
        ? kanbanColumns.last
        : boardColumns.last;
    final doneTasks = tasks.where((task) => task.status == doneColumn).length;
    final visibleTasks = filteredTasks;
    final visibleColumns = visibleBoardColumns;

    return Scaffold(
      floatingActionButton: RolePermissions.canCreateTask(widget.user)
          ? FloatingActionButton(
              onPressed: openCreateTaskScreen,
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
              child: const Icon(Icons.add_rounded, size: 30),
            )
          : null,
      bottomNavigationBar: _BoardBottomNavBar(
        onCalendarTap: openCalendarScreen,
        onAnalyticsTap: openAnalyticsScreen,
        onProfileTap: openProfileScreen,
      ),
      body: SafeArea(
        child: Column(
          children: [
            _BoardHeader(
              projectName: widget.project.name,
              projectCode: widget.project.code,
              totalTasks: totalTasks,
              doneTasks: doneTasks,
              onBack: () => Navigator.pop(context),
              onSettingsTap: openBoardConfigurationScreen,
              onApprovalTap: openRequirementsApprovalScreen,
              canConfigureBoard: RolePermissions.canManageBoard(widget.user),
              canApproveRequirements: RolePermissions.canApproveRequirements(
                widget.user,
              ),
              approvalCount: waitingApprovalCount,
            ),
            const SizedBox(height: 16),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(
                    'Bảng công việc',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: context.appTextColor,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0E7FF),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.swipe_rounded,
                          size: 16,
                          color: Color(0xFF4338CA),
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Vuốt ngang',
                          style: TextStyle(
                            color: Color(0xFF4338CA),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _BoardFilterCard(
                taskSearchController: taskSearchController,
                selectedStatus: selectedStatusFilter,
                selectedPriority: selectedPriorityFilter,
                selectedChecklistCount: selectedChecklistCountFilter,
                selectedCommentCount: selectedCommentCountFilter,
                selectedSort: selectedTaskSort,
                boardColumns: boardColumns,
                visibleCount: visibleTasks.length,
                totalCount: tasks.length,
                onSearchChanged: (_) => setState(() {}),
                onStatusChanged: (value) {
                  setState(() {
                    selectedStatusFilter = value;
                  });
                },
                onPriorityChanged: (value) {
                  setState(() {
                    selectedPriorityFilter = value;
                  });
                },
                onChecklistCountChanged: (value) {
                  setState(() {
                    selectedChecklistCountFilter = value;
                  });
                },
                onCommentCountChanged: (value) {
                  setState(() {
                    selectedCommentCountFilter = value;
                  });
                },
                onSortChanged: (value) {
                  setState(() {
                    selectedTaskSort = value;
                  });
                },
              ),
            ),

            const SizedBox(height: 14),

            Expanded(
              child: visibleColumns.isEmpty
                  ? const _BoardEmptyState(
                      message: 'Không có trạng thái phù hợp bộ lọc.',
                    )
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      itemCount: visibleColumns.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 16),
                      itemBuilder: (context, index) {
                        final columnName = visibleColumns[index];
                        final columnTasks = visibleTasks
                            .where((task) => task.status == columnName)
                            .toList();

                        return DragTarget<MockTask>(
                          onWillAcceptWithDetails: (details) => true,
                          onAcceptWithDetails: (details) {
                            moveTaskToColumn(details.data, columnName);
                          },
                          builder: (context, candidateData, rejectedData) {
                            final isHovering = candidateData.isNotEmpty;

                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 340,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isHovering
                                    ? const Color(0xFFE0E7FF)
                                    : context.appSurface,
                                borderRadius: BorderRadius.circular(26),
                                border: Border.all(
                                  color: isHovering
                                      ? const Color(0xFF4F46E5)
                                      : context.appBorderColor,
                                  width: 1.3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: context.isDarkMode ? 0.24 : 0.06,
                                    ),
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _ColumnHeader(
                                    title: columnName,
                                    count: columnTasks.length,
                                    index: index,
                                  ),
                                  const SizedBox(height: 14),

                                  Expanded(
                                    child: columnTasks.isEmpty
                                        ? _EmptyColumn(columnName: columnName)
                                        : ListView.separated(
                                            itemCount: columnTasks.length,
                                            separatorBuilder: (_, _) =>
                                                const SizedBox(height: 12),
                                            itemBuilder: (context, taskIndex) {
                                              final task =
                                                  columnTasks[taskIndex];

                                              final taskWidget =
                                                  GestureDetector(
                                                    onTap: () =>
                                                        openTaskDetail(task),
                                                    child: _TaskCard(
                                                      task: task,
                                                    ),
                                                  );

                                              if (!RolePermissions.canManageBoard(
                                                widget.user,
                                              )) {
                                                return taskWidget;
                                              }

                                              return LongPressDraggable<
                                                MockTask
                                              >(
                                                data: task,
                                                feedback: Material(
                                                  color: Colors.transparent,
                                                  child: SizedBox(
                                                    width: 280,
                                                    child: _TaskCard(
                                                      task: task,
                                                      isDragging: true,
                                                    ),
                                                  ),
                                                ),
                                                childWhenDragging: Opacity(
                                                  opacity: 0.35,
                                                  child: _TaskCard(task: task),
                                                ),
                                                child: taskWidget,
                                              );
                                            },
                                          ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BoardFilterCard extends StatelessWidget {
  final TextEditingController taskSearchController;
  final String selectedStatus;
  final String selectedPriority;
  final String selectedChecklistCount;
  final String selectedCommentCount;
  final String selectedSort;
  final List<String> boardColumns;
  final int visibleCount;
  final int totalCount;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onPriorityChanged;
  final ValueChanged<String> onChecklistCountChanged;
  final ValueChanged<String> onCommentCountChanged;
  final ValueChanged<String> onSortChanged;

  const _BoardFilterCard({
    required this.taskSearchController,
    required this.selectedStatus,
    required this.selectedPriority,
    required this.selectedChecklistCount,
    required this.selectedCommentCount,
    required this.selectedSort,
    required this.boardColumns,
    required this.visibleCount,
    required this.totalCount,
    required this.onSearchChanged,
    required this.onStatusChanged,
    required this.onPriorityChanged,
    required this.onChecklistCountChanged,
    required this.onCommentCountChanged,
    required this.onSortChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: context.isDarkMode ? 0.22 : 0.055,
            ),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Lọc task trong project',
                  style: TextStyle(
                    color: context.appTextColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E7FF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$visibleCount/$totalCount task',
                  style: const TextStyle(
                    color: Color(0xFF4338CA),
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: taskSearchController,
            onChanged: onSearchChanged,
            decoration: _boardInputDecoration(
              'Tìm task theo tên',
              icon: Icons.search_rounded,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _BoardFilterDropdown(
                  width: 150,
                  label: 'Trạng thái',
                  value: selectedStatus,
                  options: [
                    const _BoardFilterOption(value: 'all', label: 'Tất cả'),
                    ...boardColumns.map(
                      (status) =>
                          _BoardFilterOption(value: status, label: status),
                    ),
                  ],
                  onChanged: onStatusChanged,
                ),
                const SizedBox(width: 10),
                _BoardFilterDropdown(
                  width: 140,
                  label: 'Ưu tiên',
                  value: selectedPriority,
                  options: const [
                    _BoardFilterOption(value: 'all', label: 'Tất cả'),
                    _BoardFilterOption(value: 'High', label: 'Cao'),
                    _BoardFilterOption(value: 'Medium', label: 'Trung bình'),
                    _BoardFilterOption(value: 'Low', label: 'Thấp'),
                  ],
                  onChanged: onPriorityChanged,
                ),
                const SizedBox(width: 10),
                _BoardFilterDropdown(
                  width: 150,
                  label: 'Checklist',
                  value: selectedChecklistCount,
                  options: const [
                    _BoardFilterOption(value: 'all', label: 'Tất cả'),
                    _BoardFilterOption(value: 'none', label: '0 item'),
                    _BoardFilterOption(value: '1-5', label: '1 - 5 item'),
                    _BoardFilterOption(value: '6+', label: 'Từ 6 item'),
                  ],
                  onChanged: onChecklistCountChanged,
                ),
                const SizedBox(width: 10),
                _BoardFilterDropdown(
                  width: 150,
                  label: 'Bình luận',
                  value: selectedCommentCount,
                  options: const [
                    _BoardFilterOption(value: 'all', label: 'Tất cả'),
                    _BoardFilterOption(value: 'none', label: '0 comment'),
                    _BoardFilterOption(value: '1-3', label: '1 - 3'),
                    _BoardFilterOption(value: '4+', label: 'Từ 4'),
                  ],
                  onChanged: onCommentCountChanged,
                ),
                const SizedBox(width: 10),
                _BoardFilterDropdown(
                  width: 210,
                  label: 'Sắp xếp',
                  value: selectedSort,
                  options: const [
                    _BoardFilterOption(value: 'az', label: 'Tên A - Z'),
                    _BoardFilterOption(value: 'za', label: 'Tên Z - A'),
                    _BoardFilterOption(
                      value: 'checklistAsc',
                      label: 'Ít checklist trước',
                    ),
                    _BoardFilterOption(
                      value: 'checklistDesc',
                      label: 'Nhiều checklist trước',
                    ),
                    _BoardFilterOption(
                      value: 'commentsAsc',
                      label: 'Ít bình luận trước',
                    ),
                    _BoardFilterOption(
                      value: 'commentsDesc',
                      label: 'Nhiều bình luận trước',
                    ),
                  ],
                  onChanged: onSortChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardFilterOption {
  final String value;
  final String label;

  const _BoardFilterOption({required this.value, required this.label});
}

class _BoardFilterDropdown extends StatelessWidget {
  final double width;
  final String label;
  final String value;
  final List<_BoardFilterOption> options;
  final ValueChanged<String> onChanged;

  const _BoardFilterDropdown({
    required this.width,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: context.appSurfaceContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: value,
            isExpanded: true,
            menuMaxHeight: 280,
            borderRadius: BorderRadius.circular(16),
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: context.appMutedTextColor,
            ),
            selectedItemBuilder: (context) {
              return options.map((option) {
                return _BoardSelectedFilterValue(
                  label: label,
                  value: option.label,
                );
              }).toList();
            },
            items: options.map((option) {
              return DropdownMenuItem<String>(
                value: option.value,
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.appTextColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            }).toList(),
            onChanged: (nextValue) {
              if (nextValue != null) onChanged(nextValue);
            },
          ),
        ),
      ),
    );
  }
}

class _BoardSelectedFilterValue extends StatelessWidget {
  final String label;
  final String value;

  const _BoardSelectedFilterValue({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: context.appMutedTextColor,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: context.appTextColor,
            fontSize: 13,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        ),
      ],
    );
  }
}

class _BoardEmptyState extends StatelessWidget {
  final String message;

  const _BoardEmptyState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: context.appBorderColor),
        ),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.appMutedTextColor,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

InputDecoration _boardInputDecoration(String label, {IconData? icon}) {
  return InputDecoration(
    hintText: label,
    prefixIcon: icon == null ? null : Icon(icon),
    filled: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    ),
  );
}

class _BoardHeader extends StatelessWidget {
  final String projectName;
  final String projectCode;
  final int totalTasks;
  final int doneTasks;
  final VoidCallback onBack;
  final VoidCallback onSettingsTap;
  final VoidCallback onApprovalTap;
  final bool canConfigureBoard;
  final bool canApproveRequirements;
  final int approvalCount;

  const _BoardHeader({
    required this.projectName,
    required this.projectCode,
    required this.totalTasks,
    required this.doneTasks,
    required this.onBack,
    required this.onSettingsTap,
    required this.onApprovalTap,
    required this.canConfigureBoard,
    required this.canApproveRequirements,
    required this.approvalCount,
  });

  @override
  Widget build(BuildContext context) {
    final progress = totalTasks == 0 ? 0.0 : doneTasks / totalTasks;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      projectCode,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      projectName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              if (canApproveRequirements) ...[
                InkWell(
                  onTap: onApprovalTap,
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.fact_check_rounded,
                          color: Colors.white,
                        ),
                      ),
                      if (approvalCount > 0)
                        Positioned(
                          top: -6,
                          right: -6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF97316),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$approvalCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
              ],

              if (canConfigureBoard)
                InkWell(
                  onTap: onSettingsTap,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.tune_rounded, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$doneTasks/$totalTasks done',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ColumnHeader extends StatelessWidget {
  final String title;
  final int count;
  final int index;

  const _ColumnHeader({
    required this.title,
    required this.count,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    final color = _getColumnColor(index);

    return Row(
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: context.appTextColor,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$count',
            style: TextStyle(color: color, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }

  Color _getColumnColor(int index) {
    final colors = [
      const Color(0xFF64748B),
      const Color(0xFF2563EB),
      const Color(0xFFF59E0B),
      const Color(0xFF22C55E),
    ];

    return colors[index % colors.length];
  }
}

class _TaskCard extends StatelessWidget {
  final MockTask task;
  final bool isDragging;

  const _TaskCard({required this.task, this.isDragging = false});

  @override
  Widget build(BuildContext context) {
    final progress = task.checklistTotal == 0
        ? 0.0
        : task.checklistDone / task.checklistTotal;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.appSurfaceContainer,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDragging ? const Color(0xFF4F46E5) : context.appBorderColor,
          width: isDragging ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: isDragging ? 0.2 : (context.isDarkMode ? 0.2 : 0.05),
            ),
            blurRadius: isDragging ? 22 : 12,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PriorityBadge(priority: task.priority),
          const SizedBox(height: 10),
          Text(
            task.title,
            style: TextStyle(
              color: context.appTextColor,
              fontSize: 16,
              height: 1.25,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            task.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.appMutedTextColor,
              fontSize: 13,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),

          Row(
            children: [
              Icon(
                Icons.checklist_rounded,
                size: 18,
                color: context.appMutedTextColor,
              ),
              const SizedBox(width: 6),
              Text(
                '${task.checklistDone}/${task.checklistTotal}',
                style: TextStyle(
                  color: context.appTextColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: context.appBorderColor,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF4F46E5),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: const Color(0xFF6366F1),
                child: Text(
                  task.assigneeAvatar,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  task.assigneeName,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.appTextColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 16,
                color: context.appMutedTextColor,
              ),
              const SizedBox(width: 4),
              Text(
                '${task.commentCount}',
                style: TextStyle(
                  color: context.appMutedTextColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: context.appSurface,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: context.appMutedTextColor,
                ),
                const SizedBox(width: 6),
                Text(
                  'Hạn: ${task.dueDate}',
                  style: TextStyle(
                    color: context.appMutedTextColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PriorityBadge extends StatelessWidget {
  final String priority;

  const _PriorityBadge({required this.priority});

  @override
  Widget build(BuildContext context) {
    final config = _getPriorityConfig(priority);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: config.color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        config.label,
        style: TextStyle(
          color: config.color,
          fontWeight: FontWeight.w900,
          fontSize: 12,
        ),
      ),
    );
  }

  _PriorityConfig _getPriorityConfig(String priority) {
    switch (priority) {
      case 'High':
        return _PriorityConfig(label: 'Cao', color: const Color(0xFFEF4444));
      case 'Medium':
        return _PriorityConfig(
          label: 'Trung bình',
          color: const Color(0xFFF59E0B),
        );
      default:
        return _PriorityConfig(label: 'Thấp', color: const Color(0xFF22C55E));
    }
  }
}

class _PriorityConfig {
  final String label;
  final Color color;

  _PriorityConfig({required this.label, required this.color});
}

class _EmptyColumn extends StatelessWidget {
  final String columnName;

  const _EmptyColumn({required this.columnName});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.appBorderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inbox_outlined,
              color: context.appMutedTextColor,
              size: 38,
            ),
            const SizedBox(height: 10),
            Text(
              'Chưa có task trong "$columnName"',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.appMutedTextColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BoardBottomNavBar extends StatelessWidget {
  final VoidCallback onCalendarTap;
  final VoidCallback onAnalyticsTap;
  final VoidCallback onProfileTap;

  const _BoardBottomNavBar({
    required this.onCalendarTap,
    required this.onAnalyticsTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: 1,
      height: 72,
      onDestinationSelected: (index) {
        if (index == 0) {
          AppNavigation.goHome(context);
        }

        if (index == 1) {
          return;
        }

        if (index == 2) {
          onCalendarTap();
        }

        if (index == 3) {
          onAnalyticsTap();
        }

        if (index == 4) {
          onProfileTap();
        }
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Trang chủ',
        ),
        NavigationDestination(
          icon: Icon(Icons.grid_view_outlined),
          selectedIcon: Icon(Icons.grid_view_rounded),
          label: 'Bảng',
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_month_outlined),
          selectedIcon: Icon(Icons.calendar_month_rounded),
          label: 'Lịch',
        ),
        NavigationDestination(
          icon: Icon(Icons.bar_chart_outlined),
          selectedIcon: Icon(Icons.bar_chart_rounded),
          label: 'Phân tích',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Cá nhân',
        ),
      ],
    );
  }
}
