import 'package:flutter/material.dart';

import '../../data/mock_tasks.dart';
import '../../data/mock_users.dart';
import '../../services/app_data_service.dart';
import '../../utils/app_notification_service.dart';
import '../../utils/role_permissions.dart';
import 'create_edit_task_screen.dart';

class TaskDetailScreen extends StatefulWidget {
  final MockTask task;
  final MockUser? currentUser;
  final String? workspaceId;

  const TaskDetailScreen({
    super.key,
    required this.task,
    this.currentUser,
    this.workspaceId,
  });

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  late MockTask task;
  List<ChecklistItemData> checklistItems = const [];
  List<RequirementData> requirements = const [];
  List<CommentData> comments = const [];
  bool isLoading = true;
  bool isOpeningEditor = false;

  final commentController = TextEditingController();

  bool get canApproveRequirement {
    final user = widget.currentUser;
    return user != null && RolePermissions.canApproveRequirements(user);
  }

  bool get canEditTask {
    final user = widget.currentUser;
    return user != null && RolePermissions.canEditTask(user);
  }

  bool get canSubmitRequirement {
    final user = widget.currentUser;
    return user != null &&
        RolePermissions.isMember(user) &&
        task.assigneeId == user.id;
  }

  @override
  void initState() {
    super.initState();
    task = widget.task;
    loadDetail();
  }

  @override
  void dispose() {
    commentController.dispose();
    super.dispose();
  }

  Future<void> loadDetail() async {
    try {
      final detail = await AppDataService.fetchTaskDetail(task.id);
      if (!mounted) return;
      setState(() {
        task = detail.task;
        checklistItems = detail.checklistItems;
        requirements = detail.requirements;
        comments = detail.comments;
        isLoading = false;
      });
      if (widget.currentUser?.id == detail.task.assigneeId) {
        await AppNotificationService.scheduleTaskDeadlineReminder(detail.task);
      } else {
        await AppNotificationService.cancelTaskDeadlineReminders(
          detail.task.id,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        checklistItems = List.generate(
          task.checklistTotal,
          (index) => ChecklistItemData(
            id: 'local_$index',
            taskId: task.id,
            title: 'Checklist ${index + 1}',
            isCompleted: index < task.checklistDone,
            position: index + 1,
          ),
        );
        requirements = const [];
        comments = const [];
        isLoading = false;
      });
    }
  }

  Future<void> toggleChecklist(ChecklistItemData item) async {
    final updatedValue = !item.isCompleted;
    setState(() {
      checklistItems = checklistItems.map((current) {
        if (current.id != item.id) return current;
        return ChecklistItemData(
          id: current.id,
          taskId: current.taskId,
          title: current.title,
          isCompleted: updatedValue,
          position: current.position,
        );
      }).toList();
    });

    try {
      await AppDataService.updateChecklistItem(
        id: item.id,
        isCompleted: updatedValue,
      );
      if (widget.currentUser?.id == task.assigneeId) {
        await AppNotificationService.showTaskUpdated(task);
      }
    } catch (error) {
      showMessage('Không thể cập nhật checklist: $error');
      loadDetail();
    }
  }

  Future<void> submitRequirement(RequirementData requirement) async {
    if (!canSubmitRequirement) {
      showMessage('Chỉ người được giao task mới có thể gửi yêu cầu duyệt.');
      return;
    }
    try {
      await AppDataService.submitRequirement(requirement.id);
      await loadDetail();
      showMessage('Đã gửi yêu cầu duyệt cho quản lý');
    } catch (error) {
      showMessage('Không thể gửi yêu cầu duyệt: $error');
    }
  }

  Future<void> approveRequirement(RequirementData requirement) async {
    try {
      await AppDataService.reviewRequirement(
        requirementId: requirement.id,
        status: 'APPROVED',
      );
      if (widget.currentUser?.id == task.assigneeId) {
        await AppNotificationService.showApprovalResult(
          task: task,
          approved: true,
        );
      }
      await loadDetail();
      showMessage('Đã phê duyệt yêu cầu');
    } catch (error) {
      showMessage('Không thể phê duyệt: $error');
    }
  }

  Future<void> rejectRequirement(RequirementData requirement) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const RequirementRejectionDialog(),
    );

    if (reason == null || !mounted) return;

    try {
      await AppDataService.reviewRequirement(
        requirementId: requirement.id,
        status: 'REJECTED',
        rejectReason: reason,
      );
      if (widget.currentUser?.id == task.assigneeId) {
        await AppNotificationService.showApprovalResult(
          task: task,
          approved: false,
        );
      }
      await loadDetail();
      showMessage('Đã từ chối yêu cầu');
    } catch (error) {
      showMessage('Không thể từ chối: $error');
    }
  }

  Future<void> addComment() async {
    final content = commentController.text.trim();
    if (content.isEmpty) {
      showMessage('Vui lòng nhập nội dung bình luận');
      return;
    }

    try {
      final comment = await AppDataService.addComment(
        taskId: task.id,
        content: content,
      );
      setState(() {
        comments = [...comments, comment];
        commentController.clear();
      });
      if (widget.currentUser?.id == task.assigneeId) {
        await AppNotificationService.showCommentAdded(task);
      }
    } catch (error) {
      showMessage('Không thể thêm bình luận: $error');
    }
  }

  Future<void> openEditTask() async {
    if (!canEditTask || isOpeningEditor) return;
    setState(() => isOpeningEditor = true);

    try {
      var workspaceId = widget.workspaceId ?? '';
      if (workspaceId.isEmpty) {
        final project = await AppDataService.fetchProject(task.projectId);
        workspaceId = project.workspaceId;
      }
      if (workspaceId.isEmpty) {
        throw StateError('Không xác định được workspace của task.');
      }
      if (!mounted) return;

      final updatedTask = await Navigator.push<MockTask>(
        context,
        MaterialPageRoute(
          builder: (_) => CreateEditTaskScreen(
            projectId: task.projectId,
            workspaceId: workspaceId,
            existingTask: task,
            currentUser: widget.currentUser,
          ),
        ),
      );
      if (!mounted || updatedTask == null) return;

      setState(() => task = updatedTask);
      await loadDetail();
      if (mounted) showMessage('Đã cập nhật và phân công lại task.');
    } catch (error) {
      if (mounted) showMessage('Không thể mở chỉnh sửa task: $error');
    } finally {
      if (mounted) setState(() => isOpeningEditor = false);
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF5F7FB),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final checklistDone = checklistItems
        .where((item) => item.isCompleted)
        .length;
    final checklistProgress = checklistItems.isEmpty
        ? 0.0
        : checklistDone / checklistItems.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: Text(task.title),
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        actions: [
          if (canEditTask)
            IconButton(
              tooltip: 'Chỉnh sửa và phân công',
              onPressed: isOpeningEditor ? null : openEditTask,
              icon: isOpeningEditor
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.edit_rounded),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadDetail,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
          children: [
            _OverviewCard(task: task),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Mô tả công việc',
              icon: Icons.description_outlined,
              child: Text(
                task.description,
                style: const TextStyle(color: Color(0xFF4B5563), height: 1.45),
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Yêu cầu kỹ thuật từ quản lý',
              icon: Icons.verified_user_outlined,
              child: requirements.isEmpty
                  ? const Text('Chưa có yêu cầu kỹ thuật')
                  : Column(
                      children: requirements.map((requirement) {
                        return _RequirementTile(
                          requirement: requirement,
                          managerMode: canApproveRequirement,
                          canSubmit: canSubmitRequirement,
                          onSubmit: () => submitRequirement(requirement),
                          onApprove: () => approveRequirement(requirement),
                          onReject: () => rejectRequirement(requirement),
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Checklist',
              icon: Icons.checklist_rounded,
              trailing: Text(
                '$checklistDone/${checklistItems.length}',
                style: const TextStyle(
                  color: Color(0xFF4F46E5),
                  fontWeight: FontWeight.w900,
                ),
              ),
              child: Column(
                children: [
                  LinearProgressIndicator(value: checklistProgress),
                  const SizedBox(height: 12),
                  if (checklistItems.isEmpty)
                    const Text('Chưa có checklist')
                  else
                    ...checklistItems.map((item) {
                      return Material(
                        color: Colors.transparent,
                        child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: item.isCompleted,
                          onChanged: (_) => toggleChecklist(item),
                          title: Text(item.title),
                        ),
                      );
                    }),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Bình luận',
              icon: Icons.chat_bubble_outline_rounded,
              child: Column(
                children: [
                  if (comments.isEmpty)
                    const Text('Chưa có bình luận')
                  else
                    ...comments.map((comment) {
                      return _CommentBubble(comment: comment);
                    }),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: commentController,
                          decoration: const InputDecoration(
                            hintText: 'Nhập bình luận...',
                            filled: true,
                            fillColor: Color(0xFFF3F4F6),
                            border: OutlineInputBorder(
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton.filled(
                        onPressed: addComment,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RequirementRejectionDialog extends StatefulWidget {
  const RequirementRejectionDialog({super.key});

  @override
  State<RequirementRejectionDialog> createState() =>
      _RequirementRejectionDialogState();
}

class _RequirementRejectionDialogState
    extends State<RequirementRejectionDialog> {
  late final TextEditingController reasonController;
  late final FocusNode reasonFocusNode;
  String? errorText;

  @override
  void initState() {
    super.initState();
    reasonController = TextEditingController();
    reasonFocusNode = FocusNode();
  }

  @override
  void dispose() {
    reasonFocusNode.dispose();
    reasonController.dispose();
    super.dispose();
  }

  void close() {
    reasonFocusNode.unfocus();
    Navigator.of(context).pop();
  }

  void submit() {
    final reason = reasonController.text.trim();
    if (reason.isEmpty) {
      setState(() => errorText = 'Vui lòng nhập lý do từ chối');
      reasonFocusNode.requestFocus();
      return;
    }

    reasonFocusNode.unfocus();
    Navigator.of(context).pop(reason);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Lý do từ chối'),
      content: TextField(
        controller: reasonController,
        focusNode: reasonFocusNode,
        autofocus: true,
        minLines: 2,
        maxLines: 3,
        textInputAction: TextInputAction.done,
        onChanged: (_) {
          if (errorText != null) setState(() => errorText = null);
        },
        onSubmitted: (_) => submit(),
        decoration: InputDecoration(
          hintText: 'Nhập lý do cần sửa đổi...',
          errorText: errorText,
        ),
      ),
      actions: [
        TextButton(onPressed: close, child: const Text('Hủy')),
        FilledButton(onPressed: submit, child: const Text('Xác nhận')),
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  final MockTask task;

  const _OverviewCard({required this.task});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            task.title,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Badge(
                label: task.priority,
                color: _priorityColor(task.priority),
              ),
              _Badge(label: task.status, color: const Color(0xFF4F46E5)),
              _Badge(
                label: 'Hạn: ${task.dueDate}',
                color: const Color(0xFF2563EB),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              CircleAvatar(child: Text(task.assigneeAvatar)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  task.assigneeName,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _priorityColor(String priority) {
    switch (priority) {
      case 'High':
        return const Color(0xFFEF4444);
      case 'Medium':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF22C55E);
    }
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w900),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF4F46E5)),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _RequirementTile extends StatelessWidget {
  final RequirementData requirement;
  final bool managerMode;
  final bool canSubmit;
  final VoidCallback onSubmit;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _RequirementTile({
    required this.requirement,
    required this.managerMode,
    required this.canSubmit,
    required this.onSubmit,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final color = switch (requirement.status) {
      'APPROVED' => const Color(0xFF22C55E),
      'REJECTED' => const Color(0xFFEF4444),
      'WAITING' => const Color(0xFFF59E0B),
      _ => const Color(0xFF6B7280),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            requirement.title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _Badge(label: requirement.statusLabel, color: color),
              const Spacer(),
              if (!managerMode &&
                  canSubmit &&
                  requirement.status == 'NOT_SUBMITTED')
                TextButton(onPressed: onSubmit, child: const Text('Gửi duyệt')),
              if (managerMode && requirement.status == 'WAITING') ...[
                TextButton(
                  onPressed: onReject,
                  child: const Text(
                    'Từ chối',
                    style: TextStyle(color: Color(0xFFEF4444)),
                  ),
                ),
                ElevatedButton(
                  onPressed: onApprove,
                  child: const Text('Duyệt'),
                ),
              ],
            ],
          ),
          if (!managerMode &&
              !canSubmit &&
              requirement.status == 'NOT_SUBMITTED') ...[
            const SizedBox(height: 8),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: Color(0xFF6B7280),
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Chỉ thành viên được giao task mới có thể gửi duyệt.',
                    style: TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (requirement.rejectReason != null) ...[
            const SizedBox(height: 8),
            Text(
              'Lý do: ${requirement.rejectReason}',
              style: const TextStyle(color: Color(0xFFEF4444)),
            ),
          ],
        ],
      ),
    );
  }
}

class _CommentBubble extends StatelessWidget {
  final CommentData comment;

  const _CommentBubble({required this.comment});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${comment.name} (${comment.avatar})',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(comment.content),
          const SizedBox(height: 4),
          Text(
            comment.time,
            style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.06),
        blurRadius: 18,
        offset: const Offset(0, 8),
      ),
    ],
  );
}
