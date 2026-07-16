import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/chat_models.dart';
import '../../data/mock_users.dart';
import '../../data/mock_workspaces.dart';
import '../../services/app_data_service.dart';
import '../../services/app_realtime_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/search_utils.dart';
import 'conversation_screen.dart';

class ChatListScreen extends StatefulWidget {
  final MockUser currentUser;

  const ChatListScreen({super.key, required this.currentUser});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final TextEditingController searchController = TextEditingController();
  List<ChatConversation> conversations = const [];
  List<MockWorkspace> workspaces = const [];
  List<MockUser> users = const [];
  Timer? pollingTimer;
  StreamSubscription<RealtimeEvent>? realtimeSubscription;
  String selectedWorkspace = 'all';
  String selectedType = 'all';
  String selectedSort = 'recent';
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadData();
    unawaited(appRealtimeService.connect(widget.currentUser.id));
    realtimeSubscription = appRealtimeService.events.listen((event) {
      if (event.type == 'chat.message.created' ||
          event.type == 'chat.conversation.created') {
        unawaited(loadConversations(silent: true));
      }
    });
    pollingTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => loadConversations(silent: true),
    );
  }

  @override
  void dispose() {
    pollingTimer?.cancel();
    realtimeSubscription?.cancel();
    searchController.dispose();
    super.dispose();
  }

  Future<void> loadData() async {
    try {
      final fetchedWorkspaces = await AppDataService.fetchWorkspaces();
      final fetchedUsers = await AppDataService.fetchUsers();
      final fetchedConversations =
          await AppDataService.fetchChatConversations();
      if (!mounted) return;
      setState(() {
        workspaces = fetchedWorkspaces;
        users = fetchedUsers
            .where((user) => user.id != widget.currentUser.id)
            .toList();
        conversations = fetchedConversations;
        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        workspaces = List.from(mockWorkspaces);
        users = mockUsers
            .where((user) => user.id != widget.currentUser.id)
            .toList();
        conversations = const [];
        isLoading = false;
      });
    }
  }

  Future<void> loadConversations({bool silent = false}) async {
    try {
      final fetched = await AppDataService.fetchChatConversations(
        workspaceId: selectedWorkspace == 'all' ? null : selectedWorkspace,
        type: selectedType,
        search: searchController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        conversations = fetched;
        if (!silent) isLoading = false;
      });
    } catch (_) {
      if (!mounted || silent) return;
      setState(() {
        isLoading = false;
      });
    }
  }

  List<ChatConversation> get visibleConversations {
    final search = normalizeSearchText(searchController.text);
    final result = conversations.where((conversation) {
      final workspaceOk =
          selectedWorkspace == 'all' ||
          conversation.workspaceId == selectedWorkspace;
      final typeOk = selectedType == 'all' || conversation.type == selectedType;
      final searchOk =
          search.isEmpty ||
          normalizeSearchText(conversation.title).contains(search) ||
          normalizeSearchText(conversation.workspaceName).contains(search) ||
          conversation.members.any(
            (member) => normalizeSearchText(member.fullName).contains(search),
          );
      return workspaceOk && typeOk && searchOk;
    }).toList();

    result.sort((first, second) {
      return switch (selectedSort) {
        'az' => normalizeSearchText(
          first.title,
        ).compareTo(normalizeSearchText(second.title)),
        'unread' => second.unreadCount.compareTo(first.unreadCount),
        _ => (second.lastMessageAt ?? '').compareTo(first.lastMessageAt ?? ''),
      };
    });
    return result;
  }

  Future<void> openConversation(ChatConversation conversation) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ConversationScreen(
          currentUser: widget.currentUser,
          conversation: conversation,
        ),
      ),
    );
    await loadConversations();
  }

  Future<void> startDirectChat(MockUser user) async {
    try {
      final conversation = await AppDataService.createDirectConversation(
        targetUserId: user.id,
        workspaceId: selectedWorkspace == 'all' ? null : selectedWorkspace,
      );
      if (!mounted) return;
      Navigator.pop(context);
      await openConversation(conversation);
    } catch (error) {
      if (!mounted) return;
      showMessage('Không thể tạo chat cá nhân: $error');
    }
  }

  Future<void> createGroupChat({
    required String workspaceId,
    required String title,
    required List<String> memberIds,
  }) async {
    try {
      final conversation = await AppDataService.createGroupConversation(
        workspaceId: workspaceId,
        title: title,
        memberIds: memberIds,
      );
      if (!mounted) return;
      Navigator.pop(context);
      await openConversation(conversation);
    } catch (error) {
      if (!mounted) return;
      showMessage('Không thể tạo nhóm chat: $error');
    }
  }

  void openCreateChatSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return _CreateChatSheet(
          users: users,
          workspaces: workspaces,
          selectedWorkspace: selectedWorkspace,
          onDirectTap: startDirectChat,
          onCreateGroup: createGroupChat,
        );
      },
    );
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = visibleConversations;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: openCreateChatSheet,
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        child: const Icon(Icons.add_comment_rounded),
      ),
      appBar: AppBar(
        title: const Text('Tin nhắn'),
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: loadConversations,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
                children: [
                  _FilterCard(
                    searchController: searchController,
                    workspaces: workspaces,
                    selectedWorkspace: selectedWorkspace,
                    selectedType: selectedType,
                    selectedSort: selectedSort,
                    onSearchChanged: (_) {
                      setState(() {});
                      loadConversations(silent: true);
                    },
                    onWorkspaceChanged: (value) {
                      setState(() {
                        selectedWorkspace = value;
                      });
                      loadConversations(silent: true);
                    },
                    onTypeChanged: (value) {
                      setState(() {
                        selectedType = value;
                      });
                      loadConversations(silent: true);
                    },
                    onSortChanged: (value) {
                      setState(() {
                        selectedSort = value;
                      });
                    },
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Cuộc trò chuyện',
                          style: TextStyle(
                            color: context.appTextColor,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      Text(
                        '${visible.length}',
                        style: const TextStyle(
                          color: Color(0xFF4F46E5),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (visible.isEmpty)
                    const _EmptyChatState()
                  else
                    ...visible.map((conversation) {
                      return _ConversationTile(
                        conversation: conversation,
                        onTap: () => openConversation(conversation),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

class _FilterCard extends StatelessWidget {
  final TextEditingController searchController;
  final List<MockWorkspace> workspaces;
  final String selectedWorkspace;
  final String selectedType;
  final String selectedSort;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onWorkspaceChanged;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<String> onSortChanged;

  const _FilterCard({
    required this.searchController,
    required this.workspaces,
    required this.selectedWorkspace,
    required this.selectedType,
    required this.selectedSort,
    required this.onSearchChanged,
    required this.onWorkspaceChanged,
    required this.onTypeChanged,
    required this.onSortChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        children: [
          TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: _inputDecoration(
              'Tìm người, nhóm hoặc workspace',
            ).copyWith(prefixIcon: const Icon(Icons.search_rounded)),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: selectedWorkspace,
            isExpanded: true,
            decoration: _inputDecoration('Workspace'),
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('Tất cả workspace'),
              ),
              ...workspaces.map(
                (workspace) => DropdownMenuItem(
                  value: workspace.id,
                  child: Text(workspace.name),
                ),
              ),
            ],
            onChanged: (value) {
              if (value != null) onWorkspaceChanged(value);
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: selectedType,
                  isExpanded: true,
                  decoration: _inputDecoration('Loại'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Tất cả')),
                    DropdownMenuItem(value: 'DIRECT', child: Text('Cá nhân')),
                    DropdownMenuItem(value: 'GROUP', child: Text('Nhóm')),
                  ],
                  onChanged: (value) {
                    if (value != null) onTypeChanged(value);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: selectedSort,
                  isExpanded: true,
                  decoration: _inputDecoration('Sắp xếp'),
                  items: const [
                    DropdownMenuItem(value: 'recent', child: Text('Mới nhất')),
                    DropdownMenuItem(value: 'unread', child: Text('Chưa đọc')),
                    DropdownMenuItem(value: 'az', child: Text('Tên A - Z')),
                  ],
                  onChanged: (value) {
                    if (value != null) onSortChanged(value);
                  },
                ),
              ),
            ],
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

class _ConversationTile extends StatelessWidget {
  final ChatConversation conversation;
  final VoidCallback onTap;

  const _ConversationTile({required this.conversation, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration(context),
        child: Row(
          children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: const Color(0xFF4F46E5),
              child: Text(
                conversation.avatarText,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          conversation.title,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.appTextColor,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (conversation.unreadCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${conversation.unreadCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    conversation.lastMessage?.content ?? 'Chưa có tin nhắn',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.appMutedTextColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _MiniBadge(
                        label: conversation.type == 'GROUP'
                            ? 'Nhóm'
                            : 'Cá nhân',
                      ),
                      if (conversation.workspaceName.isNotEmpty)
                        _MiniBadge(label: conversation.workspaceName),
                      _MiniBadge(label: '${conversation.members.length} người'),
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

class _CreateChatSheet extends StatefulWidget {
  final List<MockUser> users;
  final List<MockWorkspace> workspaces;
  final String selectedWorkspace;
  final ValueChanged<MockUser> onDirectTap;
  final void Function({
    required String workspaceId,
    required String title,
    required List<String> memberIds,
  })
  onCreateGroup;

  const _CreateChatSheet({
    required this.users,
    required this.workspaces,
    required this.selectedWorkspace,
    required this.onDirectTap,
    required this.onCreateGroup,
  });

  @override
  State<_CreateChatSheet> createState() => _CreateChatSheetState();
}

class _CreateChatSheetState extends State<_CreateChatSheet> {
  final TextEditingController groupTitleController = TextEditingController();
  late String workspaceId;
  final Set<String> selectedUserIds = {};
  bool groupMode = false;

  @override
  void initState() {
    super.initState();
    workspaceId = widget.selectedWorkspace == 'all'
        ? (widget.workspaces.isEmpty ? '' : widget.workspaces.first.id)
        : widget.selectedWorkspace;
  }

  @override
  void dispose() {
    groupTitleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFFE5E7EB),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Tạo cuộc trò chuyện',
                    style: TextStyle(
                      color: context.appTextColor,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('1-1')),
                    ButtonSegment(value: true, label: Text('Nhóm')),
                  ],
                  selected: {groupMode},
                  onSelectionChanged: (value) {
                    setState(() {
                      groupMode = value.first;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (groupMode) ...[
              DropdownButtonFormField<String>(
                value: workspaceId.isEmpty ? null : workspaceId,
                isExpanded: true,
                decoration: _sheetInputDecoration('Workspace nhóm'),
                items: widget.workspaces.map((workspace) {
                  return DropdownMenuItem(
                    value: workspace.id,
                    child: Text(workspace.name),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      workspaceId = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: groupTitleController,
                decoration: _sheetInputDecoration('Tên nhóm chat'),
              ),
              const SizedBox(height: 12),
            ],
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.users.length,
                itemBuilder: (context, index) {
                  final user = widget.users[index];
                  final selected = selectedUserIds.contains(user.id);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(child: Text(user.avatarText)),
                    title: Text(user.fullName),
                    subtitle: Text('${user.role} • ${user.email}'),
                    trailing: groupMode
                        ? Checkbox(
                            value: selected,
                            onChanged: (_) {
                              setState(() {
                                if (selected) {
                                  selectedUserIds.remove(user.id);
                                } else {
                                  selectedUserIds.add(user.id);
                                }
                              });
                            },
                          )
                        : const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      if (groupMode) {
                        setState(() {
                          if (selected) {
                            selectedUserIds.remove(user.id);
                          } else {
                            selectedUserIds.add(user.id);
                          }
                        });
                      } else {
                        widget.onDirectTap(user);
                      }
                    },
                  );
                },
              ),
            ),
            if (groupMode) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () {
                    final title = groupTitleController.text.trim();
                    if (workspaceId.isEmpty ||
                        title.isEmpty ||
                        selectedUserIds.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Chọn workspace, tên nhóm và thành viên.',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      return;
                    }
                    widget.onCreateGroup(
                      workspaceId: workspaceId,
                      title: title,
                      memberIds: selectedUserIds.toList(),
                    );
                  },
                  icon: const Icon(Icons.groups_rounded),
                  label: const Text('Tạo nhóm chat'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  InputDecoration _sheetInputDecoration(String label) {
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

class _MiniBadge extends StatelessWidget {
  final String label;

  const _MiniBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE0E7FF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF4338CA),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EmptyChatState extends StatelessWidget {
  const _EmptyChatState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _cardDecoration(context),
      child: Text(
        'Chưa có cuộc trò chuyện phù hợp. Bấm + để nhắn cá nhân hoặc tạo nhóm theo workspace.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: context.appMutedTextColor,
          fontWeight: FontWeight.w800,
          height: 1.4,
        ),
      ),
    );
  }
}

BoxDecoration _cardDecoration(BuildContext context) {
  return BoxDecoration(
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
  );
}
