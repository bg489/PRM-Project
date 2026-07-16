class WorkspaceMember {
  final String id;
  final String email;
  final String fullName;
  final String globalRole;
  final String workspaceRole;
  final String avatarText;
  final bool isActive;
  final bool isOwner;

  const WorkspaceMember({
    required this.id,
    required this.email,
    required this.fullName,
    required this.globalRole,
    required this.workspaceRole,
    required this.avatarText,
    required this.isActive,
    required this.isOwner,
  });

  factory WorkspaceMember.fromJson(Map<String, dynamic> json) {
    return WorkspaceMember(
      id: json['id']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      globalRole: json['globalRole']?.toString() ?? 'Member',
      workspaceRole: json['workspaceRole']?.toString() ?? 'Member',
      avatarText: json['avatarText']?.toString() ?? 'NA',
      isActive: json['isActive'] != false,
      isOwner: json['isOwner'] == true,
    );
  }
}
