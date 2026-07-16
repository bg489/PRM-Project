import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_users.dart';
import '../../data/mock_workspaces.dart';
import '../../data/workspace_member.dart';
import '../../services/app_data_service.dart';
import '../../utils/search_utils.dart';

class WorkspaceMembersScreen extends StatefulWidget {
  final MockWorkspace workspace;
  final MockUser currentUser;

  const WorkspaceMembersScreen({
    super.key,
    required this.workspace,
    required this.currentUser,
  });

  @override
  State<WorkspaceMembersScreen> createState() => _WorkspaceMembersScreenState();
}

class _WorkspaceMembersScreenState extends State<WorkspaceMembersScreen> {
  final TextEditingController searchController = TextEditingController();
  List<WorkspaceMember> members = const [];
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    searchController.addListener(_refreshSearch);
    loadMembers();
  }

  @override
  void dispose() {
    searchController
      ..removeListener(_refreshSearch)
      ..dispose();
    super.dispose();
  }

  void _refreshSearch() {
    if (mounted) setState(() {});
  }

  Future<void> loadMembers() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });
    }

    try {
      final fetchedMembers = await AppDataService.fetchWorkspaceMembers(
        widget.workspace.id,
      );
      if (!mounted) return;
      setState(() {
        members = fetchedMembers;
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        members = const [];
        isLoading = false;
        errorMessage = error.toString();
      });
    }
  }

  List<WorkspaceMember> get visibleMembers {
    final search = normalizeSearchText(searchController.text);
    if (search.isEmpty) return members;

    return members.where((member) {
      return normalizeSearchText(member.fullName).contains(search) ||
          normalizeSearchText(member.email).contains(search) ||
          normalizeSearchText(member.workspaceRole).contains(search) ||
          normalizeSearchText(member.globalRole).contains(search);
    }).toList();
  }

  int get managerCount {
    return members
        .where(
          (member) =>
              member.isOwner || member.workspaceRole.toLowerCase() == 'manager',
        )
        .length;
  }

  Future<void> copyEmail(String email) async {
    await Clipboard.setData(ClipboardData(text: email));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép $email'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredMembers = visibleMembers;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        toolbarHeight: 76,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: const Color(0xFF4F46E5),
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Color(0xFF2563EB),
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.workspace.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 19,
              ),
            ),
            Text(
              isLoading
                  ? 'Đang tải danh sách thành viên...'
                  : 'Danh sách thành viên • ${members.length} người',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFE0E7FF),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        flexibleSpace: const SizedBox.expand(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
              ),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: loadMembers,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
          children: [
            _MemberSummaryCard(
              workspaceIcon: widget.workspace.iconText,
              totalMembers: members.length,
              managerCount: managerCount,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: 'Tìm theo tên, email hoặc vai trò',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Xóa tìm kiếm',
                        onPressed: searchController.clear,
                        icon: const Icon(Icons.close_rounded),
                      ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Danh sách thành viên',
                    style: TextStyle(
                      color: Color(0xFF111827),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                _CountPill(
                  label: '${filteredMembers.length}/${members.length}',
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 52),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (errorMessage != null)
              _LoadErrorCard(message: errorMessage!, onRetry: loadMembers)
            else if (filteredMembers.isEmpty)
              const _EmptyMemberCard()
            else
              ...filteredMembers.map(
                (member) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _WorkspaceMemberCard(
                    member: member,
                    isCurrentUser: member.id == widget.currentUser.id,
                    onCopyEmail: () => copyEmail(member.email),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MemberSummaryCard extends StatelessWidget {
  final String workspaceIcon;
  final int totalMembers;
  final int managerCount;

  const _MemberSummaryCard({
    required this.workspaceIcon,
    required this.totalMembers,
    required this.managerCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D111827),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
              ),
              borderRadius: BorderRadius.circular(19),
            ),
            child: Text(
              workspaceIcon,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$totalMembers thành viên',
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '$managerCount quản lý · ${totalMembers - managerCount} thành viên',
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontWeight: FontWeight.w600,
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

class _WorkspaceMemberCard extends StatelessWidget {
  final WorkspaceMember member;
  final bool isCurrentUser;
  final VoidCallback onCopyEmail;

  const _WorkspaceMemberCard({
    required this.member,
    required this.isCurrentUser,
    required this.onCopyEmail,
  });

  String get workspaceRoleLabel {
    if (member.isOwner) return 'Chủ workspace';
    if (member.workspaceRole.toLowerCase() == 'manager') return 'Quản lý';
    return 'Thành viên';
  }

  Color get roleColor {
    if (member.isOwner) return const Color(0xFF4F46E5);
    if (member.workspaceRole.toLowerCase() == 'manager') {
      return const Color(0xFF2563EB);
    }
    return const Color(0xFF059669);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isCurrentUser
              ? const Color(0xFF6366F1)
              : const Color(0xFFE5E7EB),
          width: isCurrentUser ? 1.4 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 25,
            backgroundColor: roleColor.withValues(alpha: 0.12),
            child: Text(
              member.avatarText,
              style: TextStyle(color: roleColor, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF111827),
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (isCurrentUser) ...[
                      const SizedBox(width: 7),
                      const _SmallPill(label: 'Bạn', color: Color(0xFF4F46E5)),
                    ],
                  ],
                ),
                const SizedBox(height: 7),
                InkWell(
                  onTap: onCopyEmail,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.alternate_email_rounded,
                          size: 16,
                          color: Color(0xFF6B7280),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            member.email,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF4B5563),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.copy_rounded,
                          size: 15,
                          color: Color(0xFF9CA3AF),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _SmallPill(label: workspaceRoleLabel, color: roleColor),
                    _SmallPill(
                      label: 'Hệ thống: ${member.globalRole}',
                      color: const Color(0xFF6B7280),
                    ),
                    _SmallPill(
                      label: member.isActive ? 'Đang hoạt động' : 'Đã khóa',
                      color: member.isActive
                          ? const Color(0xFF059669)
                          : const Color(0xFFDC2626),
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

class _SmallPill extends StatelessWidget {
  final String label;
  final Color color;

  const _SmallPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final String label;

  const _CountPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFE0E7FF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF4338CA),
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _LoadErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _LoadErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626)),
          const SizedBox(height: 8),
          const Text(
            'Không thể tải danh sách thành viên',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 5),
          Text(
            message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF7F1D1D), fontSize: 12),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }
}

class _EmptyMemberCard extends StatelessWidget {
  const _EmptyMemberCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: const Column(
        children: [
          Icon(Icons.person_search_rounded, size: 38, color: Color(0xFF9CA3AF)),
          SizedBox(height: 10),
          Text(
            'Không tìm thấy thành viên phù hợp',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF6B7280),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
