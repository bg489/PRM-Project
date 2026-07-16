import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/chat_models.dart';
import '../../data/mock_users.dart';
import '../../services/app_data_service.dart';
import '../../services/app_realtime_service.dart';
import '../../utils/app_theme.dart';

class ConversationScreen extends StatefulWidget {
  final MockUser currentUser;
  final ChatConversation conversation;

  const ConversationScreen({
    super.key,
    required this.currentUser,
    required this.conversation,
  });

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final TextEditingController messageController = TextEditingController();
  final ScrollController scrollController = ScrollController();
  List<ChatMessage> messages = const [];
  Timer? pollingTimer;
  Timer? typingStopTimer;
  StreamSubscription<RealtimeEvent>? realtimeSubscription;
  final Map<String, String> typingUsers = {};
  final Map<String, Timer> typingExpiryTimers = {};
  bool isLoading = true;
  bool isSending = false;
  bool hasSentTyping = false;

  @override
  void initState() {
    super.initState();
    loadMessages();
    realtimeSubscription = appRealtimeService.events.listen(
      handleRealtimeEvent,
    );
    pollingTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => loadMessages(silent: true),
    );
  }

  @override
  void dispose() {
    pollingTimer?.cancel();
    typingStopTimer?.cancel();
    realtimeSubscription?.cancel();
    for (final timer in typingExpiryTimers.values) {
      timer.cancel();
    }
    if (hasSentTyping) {
      unawaited(sendTypingState(false));
    }
    messageController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  void handleRealtimeEvent(RealtimeEvent event) {
    final conversationId = event.data['conversationId']?.toString();
    if (conversationId != widget.conversation.id) return;

    if (event.type == 'chat.message.created') {
      final message = ChatMessage.fromJson(event.data);
      if (messages.any((item) => item.id == message.id)) return;
      if (!mounted) return;
      setState(() {
        messages = [...messages, message];
        isLoading = false;
        typingUsers.remove(message.senderId);
      });
      typingExpiryTimers.remove(message.senderId)?.cancel();
      unawaited(AppDataService.markConversationRead(widget.conversation.id));
      scrollToBottom();
      return;
    }

    if (event.type == 'chat.typing') {
      final userId = event.data['userId']?.toString() ?? '';
      final userName = event.data['userName']?.toString() ?? 'Thành viên';
      final isTyping = event.data['isTyping'] == true;
      if (userId.isEmpty || userId == widget.currentUser.id || !mounted) return;

      typingExpiryTimers.remove(userId)?.cancel();
      setState(() {
        if (isTyping) {
          typingUsers[userId] = userName;
        } else {
          typingUsers.remove(userId);
        }
      });

      if (isTyping) {
        typingExpiryTimers[userId] = Timer(const Duration(seconds: 3), () {
          if (!mounted) return;
          setState(() => typingUsers.remove(userId));
          typingExpiryTimers.remove(userId);
        });
      }
    }
  }

  void handleTypingChanged(String value) {
    typingStopTimer?.cancel();
    if (value.trim().isEmpty) {
      unawaited(sendTypingState(false));
      return;
    }

    if (!hasSentTyping) unawaited(sendTypingState(true));
    typingStopTimer = Timer(
      const Duration(milliseconds: 900),
      () => unawaited(sendTypingState(false)),
    );
  }

  Future<void> sendTypingState(bool isTyping) async {
    if (hasSentTyping == isTyping) return;
    hasSentTyping = isTyping;
    try {
      await AppDataService.updateChatTyping(
        conversationId: widget.conversation.id,
        isTyping: isTyping,
      );
    } catch (_) {
      if (isTyping) hasSentTyping = false;
    }
  }

  String get typingLabel {
    final names = typingUsers.values.toList();
    if (names.isEmpty) return '';
    if (names.length == 1) return '${names.first} đang nhập...';
    if (names.length == 2) return '${names.join(' và ')} đang nhập...';
    return '${names.take(2).join(', ')} và ${names.length - 2} người khác đang nhập...';
  }

  Future<void> loadMessages({bool silent = false}) async {
    try {
      final fetched = await AppDataService.fetchChatMessages(
        widget.conversation.id,
      );
      if (!mounted) return;
      setState(() {
        messages = fetched;
        isLoading = false;
      });
      if (!silent) scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> sendMessage() async {
    final content = messageController.text.trim();
    if (content.isEmpty || isSending) return;

    typingStopTimer?.cancel();
    unawaited(sendTypingState(false));

    setState(() {
      isSending = true;
    });

    try {
      final message = await AppDataService.sendChatMessage(
        conversationId: widget.conversation.id,
        content: content,
      );
      if (!mounted) return;
      setState(() {
        messages = [...messages, message];
        messageController.clear();
        isSending = false;
      });
      scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        isSending = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể gửi tin nhắn: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scrollController.hasClients) return;
      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white.withOpacity(0.2),
              child: Text(
                widget.conversation.avatarText,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.conversation.title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  Text(
                    widget.conversation.workspaceName.isEmpty
                        ? '${widget.conversation.members.length} thành viên'
                        : widget.conversation.workspaceName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : messages.isEmpty
                ? Center(
                    child: Text(
                      'Chưa có tin nhắn. Hãy mở lời nhẹ một câu.',
                      style: TextStyle(
                        color: context.appMutedTextColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      final isMine = message.senderId == widget.currentUser.id;
                      return _MessageBubble(message: message, isMine: isMine);
                    },
                  ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: typingUsers.isEmpty
                ? const SizedBox(height: 4)
                : Container(
                    key: ValueKey(typingLabel),
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 2),
                    child: Text(
                      typingLabel,
                      style: const TextStyle(
                        color: Color(0xFF4F46E5),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
            decoration: BoxDecoration(
              color: context.appSurface,
              border: Border(top: BorderSide(color: context.appBorderColor)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: messageController,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'Nhập tin nhắn...',
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: handleTypingChanged,
                    onSubmitted: (_) => sendMessage(),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filled(
                  onPressed: isSending ? null : sendMessage,
                  icon: isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMine;

  const _MessageBubble({required this.message, required this.isMine});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isMine ? const Color(0xFF4F46E5) : context.appSurfaceContainer,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMine ? 18 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 18),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: context.isDarkMode ? 0.2 : 0.04,
              ),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: isMine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (!isMine)
              Text(
                message.senderName,
                style: const TextStyle(
                  color: Color(0xFF4F46E5),
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            if (!isMine) const SizedBox(height: 4),
            Text(
              message.content,
              style: TextStyle(
                color: isMine ? Colors.white : context.appTextColor,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              message.time,
              style: TextStyle(
                color: isMine ? Colors.white70 : context.appMutedTextColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
