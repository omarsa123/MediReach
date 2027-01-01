import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../doctor/widgets/user_avatar.dart';
import '../../data/models/chat_message_model.dart';
import '../../data/services/chat_socket_service.dart';
import '../../data/services/unread_chat_tracker.dart';
import '../../widgets/chat_input_bar.dart';
import '../../widgets/message_bubble.dart';

/// Real-time appointment chat (patient + provider). Backend policy unchanged:
/// doctor opens the room first; patient waits until then.
class ChatView extends StatefulWidget {
  const ChatView({
    super.key,
    required this.name,
    required this.subtitle,
    required this.appointmentId,
    this.imagePath,
    this.onVideoCall,
  });

  final String name;
  final String subtitle;
  final String appointmentId;
  final String? imagePath;
  final VoidCallback? onVideoCall;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  late final ChatSocketService _chat;

  StreamSubscription? _historySub;
  StreamSubscription? _messageSub;
  StreamSubscription? _errorSub;
  StreamSubscription? _statusSub;

  final List<ChatMessage> _messages = [];
  final Set<String> _messageIds = <String>{};

  ChatConnectionStatus _status = ChatConnectionStatus.connecting;
  String? _banner;
  bool _loading = true;
  String? _pendingText;

  bool get _canSend => _status == ChatConnectionStatus.ready;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        UnreadChatTracker.instance.markRead(widget.appointmentId);
      }
    });

    _chat = ChatSocketService(appointmentId: widget.appointmentId);

    _historySub = _chat.history.listen((history) {
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(history);
        _messageIds
          ..clear()
          ..addAll(history.map((m) => m.id));
        _loading = false;
        _banner = null;
      });
      _scrollToBottom();
    });

    _messageSub = _chat.messages.listen((message) {
      if (!mounted || _messageIds.contains(message.id)) return;
      setState(() {
        _messageIds.add(message.id);
        _messages.add(message);
        if (!message.isMine) {
          UnreadChatTracker.instance.markRead(widget.appointmentId);
        }
      });
      _scrollToBottom();
    });

    _statusSub = _chat.status.listen((s) {
      if (!mounted) return;
      setState(() {
        _status = s;
        if (s == ChatConnectionStatus.ready) {
          _loading = false;
          _banner = null;
        } else if (s == ChatConnectionStatus.waitingForDoctor) {
          _loading = false;
          _banner =
              'Waiting for the doctor to open the chat. You can message once they join.';
        } else if (s == ChatConnectionStatus.windowClosed) {
          _loading = false;
          _banner =
              'Chat is closed for this appointment. The messaging window has ended.';
        } else if (s == ChatConnectionStatus.forbidden ||
            s == ChatConnectionStatus.notFound) {
          _loading = false;
          _banner = _chat.lastError ?? 'You cannot access this conversation.';
        } else if (s == ChatConnectionStatus.connecting) {
          _banner = null;
        } else if (s == ChatConnectionStatus.disconnected) {
          _banner = 'Connection lost. Reconnecting…';
        } else if (s == ChatConnectionStatus.error) {
          _loading = false;
          _banner = _chat.lastError ?? 'Something went wrong with chat.';
        }
      });
    });

    _errorSub = _chat.errors.listen((message) {
      if (!mounted) return;
      // Transient send errors while ready — show briefly without killing input.
      if (_status == ChatConnectionStatus.ready) {
        setState(() => _banner = message);
        if (_pendingText != null && _controller.text.isEmpty) {
          _controller.text = _pendingText!;
          _controller.selection = TextSelection.collapsed(
            offset: _controller.text.length,
          );
          _pendingText = null;
        }
      }
    });

    _chat.connect();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _pendingText = text;
    final ok = _chat.send(text);
    if (ok) {
      _controller.clear();
      _pendingText = null;
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _banner = null;
      _status = ChatConnectionStatus.connecting;
    });
    _chat.retryJoin();
  }

  @override
  void dispose() {
    _historySub?.cancel();
    _messageSub?.cancel();
    _errorSub?.cancel();
    _statusSub?.cancel();
    _chat.dispose();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _ChatHeader(
              name: widget.name,
              subtitle: widget.subtitle,
              imagePath: widget.imagePath,
              onVideoCall: widget.onVideoCall,
              status: _status,
            ),
            if (_banner != null) _StatusBanner(text: _banner!, status: _status, onRetry: _retry),
            if (_status == ChatConnectionStatus.connecting && _loading)
              const LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.dashAccent,
                backgroundColor: AppColors.dashBorder,
              ),
            Expanded(child: _buildBody()),
            ChatInputBar(
              controller: _controller,
              onSend: _canSend ? _send : null,
              enabled: _canSend,
              hint: _inputHint,
            ),
          ],
        ),
      ),
    );
  }

  String get _inputHint {
    switch (_status) {
      case ChatConnectionStatus.waitingForDoctor:
        return 'Waiting for the doctor to open chat…';
      case ChatConnectionStatus.windowClosed:
        return 'Chat window is closed';
      case ChatConnectionStatus.connecting:
        return 'Connecting…';
      case ChatConnectionStatus.ready:
        return 'Type a message…';
      default:
        return 'Chat unavailable';
    }
  }

  Widget _buildBody() {
    if (_loading && _messages.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.dashAccent),
            SizedBox(height: 12),
            Text(
              'Opening conversation…',
              style: TextStyle(fontSize: 13, color: AppColors.dashText),
            ),
          ],
        ),
      );
    }

    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _status == ChatConnectionStatus.waitingForDoctor
                    ? Icons.hourglass_top_rounded
                    : Icons.chat_bubble_outline_rounded,
                size: 48,
                color: AppColors.dashMuted,
              ),
              const SizedBox(height: 12),
              Text(
                _status == ChatConnectionStatus.waitingForDoctor
                    ? 'Doctor hasn\'t opened the chat yet'
                    : _status == ChatConnectionStatus.ready
                        ? 'No messages yet.\nSay hello to start the conversation.'
                        : 'No messages',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: AppColors.dashText,
                ),
              ),
              if (_status == ChatConnectionStatus.waitingForDoctor) ...[
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Check again'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.dashAccent,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      itemCount: _messages.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) => Align(
        alignment:
            _messages[i].isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: MessageBubble(message: _messages[i]),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.text,
    required this.status,
    required this.onRetry,
  });

  final String text;
  final ChatConnectionStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isWarning = status == ChatConnectionStatus.waitingForDoctor ||
        status == ChatConnectionStatus.disconnected ||
        status == ChatConnectionStatus.connecting;
    final bg = isWarning ? const Color(0xFFFFF8E7) : const Color(0xFFFFEBEE);
    final fg = isWarning ? const Color(0xFF8A4B08) : const Color(0xFFB71C1C);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: bg,
      child: Row(
        children: [
          Icon(
            isWarning ? Icons.info_outline : Icons.error_outline,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12, height: 1.35, color: fg),
            ),
          ),
          if (status == ChatConnectionStatus.waitingForDoctor ||
              status == ChatConnectionStatus.error ||
              status == ChatConnectionStatus.disconnected)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: fg,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.name,
    required this.subtitle,
    this.imagePath,
    this.onVideoCall,
    required this.status,
  });

  final String name;
  final String subtitle;
  final String? imagePath;
  final VoidCallback? onVideoCall;
  final ChatConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    final online = status == ChatConnectionStatus.ready;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 12, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.dashBorder)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back, color: AppColors.dashAccent),
          ),
          Stack(
            children: [
              UserAvatar(imagePath: imagePath, size: 42),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: online
                        ? const Color(0xFF22C55E)
                        : AppColors.dashMuted,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dashTitle,
                  ),
                ),
                Text(
                  online ? 'Connected · $subtitle' : subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.dashText),
                ),
              ],
            ),
          ),
          if (onVideoCall != null)
            IconButton(
              onPressed: onVideoCall,
              icon: const Icon(
                Icons.videocam_outlined,
                size: 26,
                color: AppColors.dashAccent,
              ),
            ),
        ],
      ),
    );
  }
}
