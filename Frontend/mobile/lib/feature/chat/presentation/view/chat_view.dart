import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../doctor/widgets/user_avatar.dart';
import '../../data/models/chat_message_model.dart';
import '../../widgets/chat_input_bar.dart';
import '../../widgets/message_bubble.dart';

/// محادثة بين المريض والدكتور (بتشتغل للطرفين)
class ChatView extends StatefulWidget {
  const ChatView({
    super.key,
    required this.name,
    required this.subtitle,
    this.imagePath,
    this.onVideoCall,
  });

  final String name;
  final String subtitle; // مثلاً: Cardiologist · Online
  final String? imagePath;
  final VoidCallback? onVideoCall;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = List.of(ChatMessage.sample);

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add(ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        isMine: true,
        timeLabel: TimeOfDay.now().format(context),
        text: text,
      ));
    });
    _controller.clear();
    // TODO: ابعتي الرسالة للـ API / socket

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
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
            ),
            Expanded(
              child: ListView.separated(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                itemCount: _messages.length + 1,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  if (i == 0) return const _DayChip(label: 'Today · Video consultation');
                  final m = _messages[i - 1];
                  return Align(
                    alignment:
                        m.isMine ? Alignment.centerRight : Alignment.centerLeft,
                    child: MessageBubble(message: m),
                  );
                },
              ),
            ),
            ChatInputBar(
              controller: _controller,
              onSend: _send,
              onAttach: () {}, // TODO: image_picker / file_picker
            ),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.dashStatBg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.dashText),
        ),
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
  });

  final String name;
  final String subtitle;
  final String? imagePath;
  final VoidCallback? onVideoCall;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 16, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.dashBorder)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back, color: AppColors.dashAccent),
          ),
          UserAvatar(imagePath: imagePath, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dashTitle,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.dashText),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onVideoCall,
            icon: const Icon(Icons.videocam_outlined,
                size: 26, color: AppColors.dashAccent),
          ),
        ],
      ),
    );
  }
}