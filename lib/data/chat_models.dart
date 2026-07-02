class ChatMember {
  final String conversationId;
  final String userId;
  final String fullName;
  final String avatarText;
  final String email;
  final String role;
  final String memberRole;

  const ChatMember({
    required this.conversationId,
    required this.userId,
    required this.fullName,
    required this.avatarText,
    required this.email,
    required this.role,
    required this.memberRole,
  });

  factory ChatMember.fromJson(Map<String, dynamic> json) {
    return ChatMember(
      conversationId: json['conversationId']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      avatarText: json['avatarText']?.toString() ?? 'NA',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'Member',
      memberRole: json['memberRole']?.toString() ?? 'Member',
    );
  }
}

class ChatMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final String senderName;
  final String senderAvatar;
  final String content;
  final String? createdAt;
  final String time;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.senderAvatar,
    required this.content,
    required this.createdAt,
    required this.time,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id']?.toString() ?? '',
      conversationId: json['conversationId']?.toString() ?? '',
      senderId: json['senderId']?.toString() ?? '',
      senderName: json['senderName']?.toString() ?? '',
      senderAvatar: json['senderAvatar']?.toString() ?? 'NA',
      content: json['content']?.toString() ?? '',
      createdAt: json['createdAt']?.toString(),
      time: json['time']?.toString() ?? '',
    );
  }
}

class ChatConversation {
  final String id;
  final String? workspaceId;
  final String workspaceName;
  final String type;
  final String title;
  final String avatarText;
  final String createdBy;
  final ChatMessage? lastMessage;
  final String? lastMessageAt;
  final int unreadCount;
  final List<ChatMember> members;

  const ChatConversation({
    required this.id,
    required this.workspaceId,
    required this.workspaceName,
    required this.type,
    required this.title,
    required this.avatarText,
    required this.createdBy,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unreadCount,
    required this.members,
  });

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    return ChatConversation(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString(),
      workspaceName: json['workspaceName']?.toString() ?? '',
      type: json['type']?.toString() ?? 'DIRECT',
      title: json['title']?.toString() ?? '',
      avatarText: json['avatarText']?.toString() ?? 'CH',
      createdBy: json['createdBy']?.toString() ?? '',
      lastMessage: json['lastMessage'] is Map<String, dynamic>
          ? ChatMessage.fromJson(json['lastMessage'] as Map<String, dynamic>)
          : null,
      lastMessageAt: json['lastMessageAt']?.toString(),
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      members: (json['members'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ChatMember.fromJson)
          .toList(),
    );
  }
}
