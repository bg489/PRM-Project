import 'package:flutter/material.dart';
import '../../data/mock_users.dart';
import '../../data/mock_tasks.dart';
import '../../data/workspace_member.dart';
import '../../services/app_data_service.dart';
import '../../utils/app_notification_service.dart';

class CreateEditTaskScreen extends StatefulWidget {
  final String projectId;
  final String workspaceId;
  final MockTask? existingTask;
  final MockUser? currentUser;

  const CreateEditTaskScreen({
    super.key,
    required this.projectId,
    required this.workspaceId,
    this.existingTask,
    this.currentUser,
  });

  @override
  State<CreateEditTaskScreen> createState() => _CreateEditTaskScreenState();
}

class _CreateEditTaskScreenState extends State<CreateEditTaskScreen> {
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final requirementController = TextEditingController();
  final checklistController = TextEditingController();

  String? selectedAssigneeId;
  String selectedAssignee = 'Chưa phân công';
  String selectedAssigneeAvatar = 'NA';
  bool isLoadingUsers = true;
  String? assigneeLoadError;
  List<WorkspaceMember> assignees = [];
  String selectedPriority = 'Medium';
  DateTime selectedDate = DateTime.now().add(const Duration(days: 5));
  bool isSaving = false;
  bool isLoadingTaskItems = false;
  String? taskItemsLoadError;

  final List<_EditableTaskItem> requirements = [];
  final List<_EditableTaskItem> checklistItems = [];

  final List<String> priorities = const ['Low', 'Medium', 'High'];

  bool get isEditMode => widget.existingTask != null;

  @override
  void initState() {
    super.initState();
    loadAssignees();

    final task = widget.existingTask;
    if (task == null) {
      requirements.add(
        const _EditableTaskItem(title: 'Yêu cầu kỹ thuật từ quản lý'),
      );
      checklistItems.add(
        const _EditableTaskItem(title: 'Kiểm tra giao diện mobile'),
      );
      return;
    }

    titleController.text = task.title;
    descriptionController.text = task.description;
    selectedAssignee = task.assigneeName;
    selectedAssigneeAvatar = task.assigneeAvatar;
    selectedAssigneeId = task.assigneeId;
    selectedPriority = task.priority;
    selectedDate = _parseTaskDueDate(task);
    isLoadingTaskItems = true;
    loadTaskItems();
  }

  Future<void> loadTaskItems() async {
    final task = widget.existingTask;
    if (task == null) return;
    if (mounted) {
      setState(() {
        isLoadingTaskItems = true;
        taskItemsLoadError = null;
      });
    }

    try {
      final detail = await AppDataService.fetchTaskDetail(task.id);
      if (!mounted) return;
      setState(() {
        requirements
          ..clear()
          ..addAll(
            detail.requirements.map(
              (item) => _EditableTaskItem(
                id: item.id,
                title: item.title,
                stateLabel: item.statusLabel,
                stateColor: _requirementStateColor(item.status),
              ),
            ),
          );
        checklistItems
          ..clear()
          ..addAll(
            detail.checklistItems.map(
              (item) => _EditableTaskItem(
                id: item.id,
                title: item.title,
                stateLabel: item.isCompleted ? 'Đã hoàn thành' : 'Chưa xong',
                stateColor: item.isCompleted
                    ? const Color(0xFF059669)
                    : const Color(0xFF6B7280),
              ),
            ),
          );
        isLoadingTaskItems = false;
        taskItemsLoadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        isLoadingTaskItems = false;
        taskItemsLoadError = error.toString();
      });
    }
  }

  Future<void> loadAssignees() async {
    try {
      final workspaceMembers = await AppDataService.fetchWorkspaceMembers(
        widget.workspaceId,
      );
      final activeUsers = workspaceMembers
          .where((user) => user.isActive)
          .toList();

      if (!mounted) return;

      setState(() {
        assignees = activeUsers;
        if (selectedAssigneeId != null &&
            !assignees.any((user) => user.id == selectedAssigneeId)) {
          selectedAssigneeId = null;
          selectedAssignee = 'Chưa phân công';
          selectedAssigneeAvatar = 'NA';
        }
        assigneeLoadError = null;
        isLoadingUsers = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        assignees = [];
        assigneeLoadError = error.toString();
        isLoadingUsers = false;
      });
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    requirementController.dispose();
    checklistController.dispose();
    super.dispose();
  }

  void addRequirement() {
    final value = requirementController.text.trim();
    if (value.isEmpty) {
      showMessage('Vui lòng nhập yêu cầu kỹ thuật');
      return;
    }

    setState(() {
      requirements.add(_EditableTaskItem(title: value));
      requirementController.clear();
    });
  }

  void addChecklistItem() {
    final value = checklistController.text.trim();
    if (value.isEmpty) {
      showMessage('Vui lòng nhập checklist');
      return;
    }

    setState(() {
      checklistItems.add(_EditableTaskItem(title: value));
      checklistController.clear();
    });
  }

  Future<void> editTaskItem(
    List<_EditableTaskItem> items,
    int index,
    String dialogTitle,
  ) async {
    final initialTitle = items[index].title;
    final updatedTitle = await showDialog<String>(
      context: context,
      builder: (_) => _EditTaskItemDialog(
        dialogTitle: dialogTitle,
        initialTitle: initialTitle,
      ),
    );
    if (updatedTitle == null || !mounted) return;
    if (index >= items.length) return;
    setState(() {
      items[index] = items[index].copyWith(title: updatedTitle);
    });
  }

  Future<void> removeTaskItem(
    List<_EditableTaskItem> items,
    int index,
    String itemLabel,
  ) async {
    final item = items[index];
    if (item.id != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text('Xóa $itemLabel?'),
            content: Text(
              '“${item.title}” sẽ bị xóa khi bạn bấm Lưu chỉnh sửa. Trạng thái liên quan của mục này cũng sẽ bị xóa.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Giữ lại'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Xóa'),
              ),
            ],
          );
        },
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => items.removeAt(index));
  }

  Future<void> pickDueDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (pickedDate == null) return;
    if (!mounted) return;

    setState(() {
      selectedDate = pickedDate;
    });
  }

  Future<void> saveTask() async {
    final title = titleController.text.trim();
    final description = descriptionController.text.trim();

    if (title.isEmpty) {
      showMessage('Tiêu đề công việc không được bỏ trống');
      return;
    }
    if (isEditMode && isLoadingTaskItems) {
      showMessage('Vui lòng chờ tải checklist và yêu cầu kỹ thuật.');
      return;
    }
    if (isEditMode && taskItemsLoadError != null) {
      showMessage('Hãy tải lại dữ liệu task trước khi lưu chỉnh sửa.');
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final normalizedDescription = description.isEmpty
          ? 'Chưa có mô tả cho công việc này.'
          : description;

      final savedTask = isEditMode
          ? await AppDataService.updateTask(
              MockTask(
                id: widget.existingTask!.id,
                listId: widget.existingTask!.listId,
                projectId: widget.projectId,
                title: title,
                description: normalizedDescription,
                creatorId: widget.existingTask!.creatorId,
                assigneeId: selectedAssigneeId,
                assigneeName: selectedAssignee,
                assigneeAvatar: selectedAssigneeAvatar,
                priority: selectedPriority,
                status: widget.existingTask!.status,
                dueDate: formatDate(selectedDate),
                checklistDone: widget.existingTask!.checklistDone,
                checklistTotal: checklistItems.length,
                commentCount: widget.existingTask!.commentCount,
              ),
              checklistItems: checklistItems
                  .map((item) => item.toJson())
                  .toList(),
              requirements: requirements.map((item) => item.toJson()).toList(),
            )
          : await AppDataService.createTask(
              projectId: widget.projectId,
              title: title,
              description: normalizedDescription,
              assigneeId: selectedAssigneeId,
              assigneeName: selectedAssignee,
              priority: selectedPriority,
              dueDate: formatDate(selectedDate),
              checklistItems: checklistItems.map((item) => item.title).toList(),
              requirements: requirements.map((item) => item.title).toList(),
            );

      if (!mounted) return;
      try {
        if (savedTask.assigneeId == widget.currentUser?.id) {
          await AppNotificationService.syncForUser(widget.currentUser!);
        }
      } catch (_) {}
      if (!mounted) return;
      Navigator.pop(context, savedTask);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        isSaving = false;
      });
      showMessage('Không thể lưu task: $error');
    }
  }

  String formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  DateTime _parseTaskDueDate(MockTask task) {
    final raw = task.dueDateFull.isNotEmpty ? task.dueDateFull : task.dueDate;
    final parts = raw.split('/');
    if (parts.length >= 2) {
      final day = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      final year = parts.length >= 3
          ? int.tryParse(parts[2])
          : DateTime.now().year;
      if (day != null && month != null && year != null) {
        final parsed = DateTime(year, month, day);
        if (parsed.day == day && parsed.month == month && parsed.year == year) {
          return parsed;
        }
      }
    }
    return DateTime.now().add(const Duration(days: 5));
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: Text(isEditMode ? 'Chỉnh sửa công việc' : 'Tạo công việc mới'),
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
          children: [
            _SectionCard(
              title: 'Thông tin công việc',
              child: Column(
                children: [
                  TextField(
                    controller: titleController,
                    decoration: _inputDecoration(
                      label: 'Tiêu đề',
                      icon: Icons.title_rounded,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: descriptionController,
                    maxLines: 4,
                    decoration: _inputDecoration(
                      label: 'Mô tả',
                      icon: Icons.description_outlined,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Phân công & Deadline',
              child: Column(
                children: [
                  isLoadingUsers
                      ? const LinearProgressIndicator()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Chạm vào một thành viên để giao việc',
                              style: TextStyle(
                                color: Color(0xFF6B7280),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (assigneeLoadError != null)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'Không thể tải thành viên workspace.',
                                        style: TextStyle(
                                          color: Color(0xFF991B1B),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: loadAssignees,
                                      child: const Text('Thử lại'),
                                    ),
                                  ],
                                ),
                              )
                            else
                              SizedBox(
                                height: 112,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: assignees.length + 1,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 10),
                                  itemBuilder: (context, index) {
                                    if (index == 0) {
                                      return _AssigneeChoiceCard(
                                        name: 'Chưa phân công',
                                        email: 'Giao lại sau',
                                        avatarText: 'NA',
                                        isSelected: selectedAssigneeId == null,
                                        onTap: () {
                                          setState(() {
                                            selectedAssigneeId = null;
                                            selectedAssignee = 'Chưa phân công';
                                            selectedAssigneeAvatar = 'NA';
                                          });
                                        },
                                      );
                                    }

                                    final assignee = assignees[index - 1];
                                    return _AssigneeChoiceCard(
                                      name: assignee.fullName,
                                      email: assignee.email,
                                      avatarText: assignee.avatarText,
                                      isSelected:
                                          selectedAssigneeId == assignee.id,
                                      onTap: () {
                                        setState(() {
                                          selectedAssigneeId = assignee.id;
                                          selectedAssignee = assignee.fullName;
                                          selectedAssigneeAvatar =
                                              assignee.avatarText;
                                        });
                                      },
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: selectedPriority,
                    decoration: _inputDecoration(
                      label: 'Mức độ ưu tiên',
                      icon: Icons.flag_outlined,
                    ),
                    items: priorities.map((priority) {
                      return DropdownMenuItem(
                        value: priority,
                        child: Text(_priorityLabel(priority)),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        selectedPriority = value;
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  Material(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: pickDueDate,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      leading: const Icon(Icons.calendar_today_outlined),
                      title: Text('Hạn chót: ${formatDate(selectedDate)}'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _EditableListSection(
              title: 'Yêu cầu kỹ thuật từ quản lý',
              controller: requirementController,
              hint: 'Thêm yêu cầu kỹ thuật',
              items: requirements,
              onAdd: addRequirement,
              onEdit: (index) =>
                  editTaskItem(requirements, index, 'Sửa yêu cầu kỹ thuật'),
              onRemove: (index) =>
                  removeTaskItem(requirements, index, 'yêu cầu kỹ thuật'),
              isLoading: isLoadingTaskItems,
              loadError: taskItemsLoadError,
              onRetry: loadTaskItems,
            ),
            const SizedBox(height: 16),
            _EditableListSection(
              title: 'Checklist',
              controller: checklistController,
              hint: 'Thêm checklist',
              items: checklistItems,
              onAdd: addChecklistItem,
              onEdit: (index) =>
                  editTaskItem(checklistItems, index, 'Sửa checklist'),
              onRemove: (index) =>
                  removeTaskItem(checklistItems, index, 'checklist'),
              isLoading: isLoadingTaskItems,
              loadError: taskItemsLoadError,
              onRetry: loadTaskItems,
            ),
          ],
        ),
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        color: Colors.white,
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed:
                isSaving ||
                    (isEditMode &&
                        (isLoadingTaskItems || taskItemsLoadError != null))
                ? null
                : saveTask,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              isEditMode && taskItemsLoadError != null
                  ? 'Hãy tải lại dữ liệu'
                  : isEditMode && isLoadingTaskItems
                  ? 'Đang tải checklist & yêu cầu...'
                  : isSaving
                  ? 'Đang lưu...'
                  : isEditMode
                  ? 'Lưu chỉnh sửa'
                  : 'Tạo mới công việc',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: const Color(0xFFF3F4F6),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    );
  }

  Color _requirementStateColor(String status) {
    return switch (status) {
      'APPROVED' => const Color(0xFF059669),
      'REJECTED' => const Color(0xFFDC2626),
      'WAITING' => const Color(0xFFD97706),
      _ => const Color(0xFF6B7280),
    };
  }

  String _priorityLabel(String priority) {
    switch (priority) {
      case 'High':
        return 'Cao';
      case 'Medium':
        return 'Trung bình';
      default:
        return 'Thấp';
    }
  }
}

class _AssigneeChoiceCard extends StatelessWidget {
  final String name;
  final String email;
  final String avatarText;
  final bool isSelected;
  final VoidCallback onTap;

  const _AssigneeChoiceCard({
    required this.name,
    required this.email,
    required this.avatarText,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 178,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE0E7FF) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF4F46E5)
                : const Color(0xFFE5E7EB),
            width: isSelected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: isSelected
                  ? const Color(0xFF4F46E5)
                  : const Color(0xFFEFF6FF),
              child: Text(
                avatarText,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF2563EB),
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF111827),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle_rounded,
                size: 20,
                color: Color(0xFF4F46E5),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _EditableTaskItem {
  final String? id;
  final String title;
  final String? stateLabel;
  final Color? stateColor;

  const _EditableTaskItem({
    this.id,
    required this.title,
    this.stateLabel,
    this.stateColor,
  });

  _EditableTaskItem copyWith({String? title}) {
    return _EditableTaskItem(
      id: id,
      title: title ?? this.title,
      stateLabel: stateLabel,
      stateColor: stateColor,
    );
  }

  Map<String, dynamic> toJson() {
    return {if (id != null) 'id': id, 'title': title};
  }
}

class _EditTaskItemDialog extends StatefulWidget {
  final String dialogTitle;
  final String initialTitle;

  const _EditTaskItemDialog({
    required this.dialogTitle,
    required this.initialTitle,
  });

  @override
  State<_EditTaskItemDialog> createState() => _EditTaskItemDialogState();
}

class _EditTaskItemDialogState extends State<_EditTaskItemDialog> {
  late final TextEditingController controller;
  late final FocusNode focusNode;
  String? errorText;

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.initialTitle);
    focusNode = FocusNode();
  }

  @override
  void dispose() {
    focusNode.dispose();
    controller.dispose();
    super.dispose();
  }

  void submit() {
    final value = controller.text.trim();
    if (value.isEmpty) {
      setState(() => errorText = 'Nội dung không được để trống');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.dialogTitle),
      content: TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: true,
        maxLines: 2,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => submit(),
        decoration: InputDecoration(
          hintText: 'Nhập nội dung mới',
          errorText: errorText,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(onPressed: submit, child: const Text('Lưu')),
      ],
    );
  }
}

class _EditableListSection extends StatelessWidget {
  final String title;
  final TextEditingController controller;
  final String hint;
  final List<_EditableTaskItem> items;
  final VoidCallback onAdd;
  final Future<void> Function(int index) onEdit;
  final Future<void> Function(int index) onRemove;
  final bool isLoading;
  final String? loadError;
  final VoidCallback onRetry;

  const _EditableListSection({
    required this.title,
    required this.controller,
    required this.hint,
    required this.items,
    required this.onAdd,
    required this.onEdit,
    required this.onRemove,
    required this.isLoading,
    required this.loadError,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: title,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: !isLoading && loadError == null,
                  onSubmitted: (_) => onAdd(),
                  decoration: InputDecoration(
                    hintText: hint,
                    filled: true,
                    fillColor: const Color(0xFFF3F4F6),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                tooltip: 'Thêm mục mới',
                onPressed: isLoading || loadError != null ? null : onAdd,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 10),
                  Text('Đang tải dữ liệu hiện có...'),
                ],
              ),
            )
          else if (loadError != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Không thể tải dữ liệu. Hãy thử lại để tránh làm mất các mục cũ.',
                      style: TextStyle(
                        color: Color(0xFF991B1B),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(onPressed: onRetry, child: const Text('Thử lại')),
                ],
              ),
            )
          else if (items.isEmpty)
            const Text(
              'Chưa có dữ liệu',
              style: TextStyle(
                color: Color(0xFF9CA3AF),
                fontWeight: FontWeight.w600,
              ),
            )
          else
            ...List.generate(items.length, (index) {
              final item = items[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(10, 7, 4, 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(radius: 14, child: Text('${index + 1}')),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF111827),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (item.stateLabel != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              item.stateLabel!,
                              style: TextStyle(
                                color:
                                    item.stateColor ?? const Color(0xFF6B7280),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sửa nội dung',
                      onPressed: () => onEdit(index),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                    IconButton(
                      tooltip: 'Xóa mục',
                      onPressed: () => onRemove(index),
                      color: const Color(0xFFDC2626),
                      icon: const Icon(Icons.delete_outline_rounded, size: 21),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
