import 'package:flutter/material.dart';

import '../../data/mock_users.dart';
import '../../data/mock_workspaces.dart';
import '../../services/app_data_service.dart';

class CreateWorkspaceScreen extends StatefulWidget {
  final MockUser currentUser;
  final MockWorkspace? existingWorkspace;

  const CreateWorkspaceScreen({
    super.key,
    required this.currentUser,
    this.existingWorkspace,
  });

  bool get isEditMode => existingWorkspace != null;

  @override
  State<CreateWorkspaceScreen> createState() => _CreateWorkspaceScreenState();
}

class _CreateWorkspaceScreenState extends State<CreateWorkspaceScreen> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();
  final TextEditingController iconController = TextEditingController(
    text: 'WS',
  );
  final TextEditingController memberSearchController = TextEditingController();

  List<MockUser> users = const [];
  final Set<String> selectedMemberIds = <String>{};
  bool isLoadingUsers = true;

  String get lockedOwnerId {
    final ownerId = widget.existingWorkspace?.ownerId;
    if (ownerId != null && ownerId.isNotEmpty) return ownerId;
    return widget.currentUser.id;
  }

  @override
  void initState() {
    super.initState();
    final workspace = widget.existingWorkspace;
    if (workspace != null) {
      nameController.text = workspace.name;
      descriptionController.text = workspace.description;
      iconController.text = workspace.iconText;
      selectedMemberIds.addAll(workspace.memberIds);
    }
    selectedMemberIds.add(lockedOwnerId);
    memberSearchController.addListener(() => setState(() {}));
    loadUsers();
  }

  Future<void> loadUsers() async {
    try {
      final fetchedUsers = await AppDataService.fetchUsers();
      if (!mounted) return;
      setState(() {
        users = fetchedUsers.where((user) => user.isActive).toList();
        isLoadingUsers = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        users = mockUsers.where((user) => user.isActive).toList();
        isLoadingUsers = false;
      });
    }
  }

  void saveWorkspace() {
    final name = nameController.text.trim();
    final description = descriptionController.text.trim();
    final iconText = normalizedIcon(iconController.text);

    if (name.isEmpty) {
      showMessage('Tên workspace không được bỏ trống');
      return;
    }

    selectedMemberIds.add(lockedOwnerId);
    final memberIds = selectedMemberIds.toList()..sort();
    final workspace = MockWorkspace(
      id:
          widget.existingWorkspace?.id ??
          'ws${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      description: description.isEmpty
          ? 'Không gian làm việc mới'
          : description,
      ownerId: lockedOwnerId,
      memberCount: memberIds.length,
      memberIds: memberIds,
      projectCount: widget.existingWorkspace?.projectCount ?? 0,
      iconText: iconText,
    );

    Navigator.pop(context, workspace);
  }

  String normalizedIcon(String value) {
    final trimmed = value.trim().toUpperCase();
    if (trimmed.isEmpty) return 'WS';
    return trimmed.substring(0, trimmed.length > 2 ? 2 : trimmed.length);
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    descriptionController.dispose();
    iconController.dispose();
    memberSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEditMode ? 'Chỉnh sửa workspace' : 'Tạo workspace';
    final buttonLabel = widget.isEditMode ? 'Lưu thay đổi' : 'Tạo workspace';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      body: SafeArea(
        child: Column(
          children: [
            _Header(title: title, onBack: () => Navigator.pop(context)),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PreviewCard(
                      nameController: nameController,
                      descriptionController: descriptionController,
                      iconController: iconController,
                      memberCount: selectedMemberIds.length,
                    ),
                    const SizedBox(height: 18),
                    _FormCard(
                      title: 'Thông tin Workspace',
                      icon: Icons.workspaces_outline,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _FieldLabel(
                            label: 'Tên workspace',
                            requiredField: true,
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: nameController,
                            onChanged: (_) => setState(() {}),
                            decoration: _inputDecoration(
                              hintText: 'Ví dụ: Team Mobile App',
                              icon: Icons.title_rounded,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const _FieldLabel(label: 'Mô tả'),
                          const SizedBox(height: 8),
                          TextField(
                            controller: descriptionController,
                            onChanged: (_) => setState(() {}),
                            maxLines: 4,
                            decoration: _inputDecoration(
                              hintText: 'Mô tả ngắn về workspace này',
                              icon: Icons.description_outlined,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const _FieldLabel(label: 'Ký hiệu icon'),
                          const SizedBox(height: 8),
                          TextField(
                            controller: iconController,
                            maxLength: 2,
                            textCapitalization: TextCapitalization.characters,
                            onChanged: (_) => setState(() {}),
                            decoration: _inputDecoration(
                              hintText: 'VD: MB',
                              icon: Icons.badge_outlined,
                            ).copyWith(counterText: ''),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    _FormCard(
                      title: 'Thành viên Workspace',
                      icon: Icons.group_add_outlined,
                      child: _MemberPicker(
                        users: users,
                        isLoading: isLoadingUsers,
                        lockedOwnerId: lockedOwnerId,
                        selectedMemberIds: selectedMemberIds,
                        searchController: memberSearchController,
                        onChanged: () => setState(() {}),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _FormCard(
                      title: 'Tổng quan',
                      icon: Icons.info_outline_rounded,
                      child: Column(
                        children: [
                          _InfoRow(
                            icon: Icons.group_outlined,
                            label: 'Số thành viên',
                            value: '${selectedMemberIds.length} thành viên',
                          ),
                          const Divider(height: 24),
                          _InfoRow(
                            icon: Icons.folder_open_outlined,
                            label: 'Số dự án',
                            value:
                                '${widget.existingWorkspace?.projectCount ?? 0} dự án',
                          ),
                          const Divider(height: 24),
                          _InfoRow(
                            icon: Icons.workspace_premium_outlined,
                            label: 'Quyền chỉnh sửa',
                            value: widget.currentUser.role,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton.icon(
            onPressed: saveWorkspace,
            icon: Icon(
              widget.isEditMode ? Icons.save_rounded : Icons.add_rounded,
            ),
            label: Text(buttonLabel),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AED),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hintText,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: const Color(0xFFF3F4F6),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String title;
  final VoidCallback onBack;

  const _Header({required this.title, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF9333EA)],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Row(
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
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.workspaces_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController descriptionController;
  final TextEditingController iconController;
  final int memberCount;

  const _PreviewCard({
    required this.nameController,
    required this.descriptionController,
    required this.iconController,
    required this.memberCount,
  });

  @override
  Widget build(BuildContext context) {
    final name = nameController.text.trim().isEmpty
        ? 'Workspace mới'
        : nameController.text.trim();
    final description = descriptionController.text.trim().isEmpty
        ? 'Không gian làm việc mới'
        : descriptionController.text.trim();
    final rawIcon = iconController.text.trim().toUpperCase();
    final iconText = rawIcon.isEmpty
        ? 'WS'
        : rawIcon.substring(0, rawIcon.length > 2 ? 2 : rawIcon.length);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF9333EA)],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C3AED).withOpacity(0.22),
            blurRadius: 18,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Text(
                iconText,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.group_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$memberCount thành viên',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberPicker extends StatelessWidget {
  final List<MockUser> users;
  final bool isLoading;
  final String lockedOwnerId;
  final Set<String> selectedMemberIds;
  final TextEditingController searchController;
  final VoidCallback onChanged;

  const _MemberPicker({
    required this.users,
    required this.isLoading,
    required this.lockedOwnerId,
    required this.selectedMemberIds,
    required this.searchController,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final search = _normalize(searchController.text);
    final visibleUsers =
        users.where((user) {
            if (search.isEmpty) return true;
            return _normalize(user.fullName).contains(search) ||
                _normalize(user.email).contains(search) ||
                _normalize(user.role).contains(search);
          }).toList()
          ..sort((first, second) => first.fullName.compareTo(second.fullName));

    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: searchController,
          decoration: InputDecoration(
            hintText: 'Tìm thành viên theo tên, email hoặc vai trò',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: const Color(0xFFF3F4F6),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _CountChip(
              icon: Icons.groups_rounded,
              label: '${selectedMemberIds.length} đã chọn',
            ),
            const _CountChip(
              icon: Icons.lock_rounded,
              label: 'Chủ workspace luôn được giữ',
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (visibleUsers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Không tìm thấy user phù hợp.',
              style: TextStyle(
                color: Color(0xFF6B7280),
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        else
          ...visibleUsers.map((user) {
            final isOwner = user.id == lockedOwnerId;
            final isSelected = selectedMemberIds.contains(user.id) || isOwner;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFFF5F3FF)
                    : const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFFC4B5FD)
                      : const Color(0xFFE5E7EB),
                ),
              ),
              child: CheckboxListTile(
                value: isSelected,
                onChanged: isOwner
                    ? null
                    : (checked) {
                        if (checked == true) {
                          selectedMemberIds.add(user.id);
                        } else {
                          selectedMemberIds.remove(user.id);
                        }
                        selectedMemberIds.add(lockedOwnerId);
                        onChanged();
                      },
                controlAffinity: ListTileControlAffinity.trailing,
                activeColor: const Color(0xFF7C3AED),
                secondary: CircleAvatar(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                  child: Text(user.avatarText),
                ),
                title: Text(
                  user.fullName,
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                subtitle: Text(
                  isOwner
                      ? '${user.email} • Chủ workspace'
                      : '${user.email} • ${user.role}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _CountChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _CountChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F3FF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFF7C3AED)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF6D28D9),
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _FormCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF7C3AED)),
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
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String label;
  final bool requiredField;

  const _FieldLabel({required this.label, this.requiredField = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF374151),
            fontWeight: FontWeight.w800,
          ),
        ),
        if (requiredField)
          const Text(
            ' *',
            style: TextStyle(
              color: Color(0xFFEF4444),
              fontWeight: FontWeight.w900,
            ),
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF7C3AED)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF374151),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF6B7280),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

String _normalize(String value) {
  const accents = {
    'à': 'a',
    'á': 'a',
    'ạ': 'a',
    'ả': 'a',
    'ã': 'a',
    'â': 'a',
    'ầ': 'a',
    'ấ': 'a',
    'ậ': 'a',
    'ẩ': 'a',
    'ẫ': 'a',
    'ă': 'a',
    'ằ': 'a',
    'ắ': 'a',
    'ặ': 'a',
    'ẳ': 'a',
    'ẵ': 'a',
    'è': 'e',
    'é': 'e',
    'ẹ': 'e',
    'ẻ': 'e',
    'ẽ': 'e',
    'ê': 'e',
    'ề': 'e',
    'ế': 'e',
    'ệ': 'e',
    'ể': 'e',
    'ễ': 'e',
    'ì': 'i',
    'í': 'i',
    'ị': 'i',
    'ỉ': 'i',
    'ĩ': 'i',
    'ò': 'o',
    'ó': 'o',
    'ọ': 'o',
    'ỏ': 'o',
    'õ': 'o',
    'ô': 'o',
    'ồ': 'o',
    'ố': 'o',
    'ộ': 'o',
    'ổ': 'o',
    'ỗ': 'o',
    'ơ': 'o',
    'ờ': 'o',
    'ớ': 'o',
    'ợ': 'o',
    'ở': 'o',
    'ỡ': 'o',
    'ù': 'u',
    'ú': 'u',
    'ụ': 'u',
    'ủ': 'u',
    'ũ': 'u',
    'ư': 'u',
    'ừ': 'u',
    'ứ': 'u',
    'ự': 'u',
    'ử': 'u',
    'ữ': 'u',
    'ỳ': 'y',
    'ý': 'y',
    'ỵ': 'y',
    'ỷ': 'y',
    'ỹ': 'y',
    'đ': 'd',
  };

  final lower = value.toLowerCase();
  final buffer = StringBuffer();
  for (final codeUnit in lower.runes) {
    final char = String.fromCharCode(codeUnit);
    buffer.write(accents[char] ?? char);
  }
  return buffer.toString();
}
