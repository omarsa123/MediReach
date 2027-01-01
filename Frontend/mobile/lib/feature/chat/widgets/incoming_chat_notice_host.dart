import 'dart:async';
import 'package:flutter/material.dart';
import '../data/services/unread_chat_tracker.dart';

/// App-wide foreground notification for incoming chat messages.
class IncomingChatNoticeHost extends StatefulWidget {
  const IncomingChatNoticeHost({super.key, required this.child, required this.navigatorKey});
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  @override
  State<IncomingChatNoticeHost> createState() => _IncomingChatNoticeHostState();
}

class _IncomingChatNoticeHostState extends State<IncomingChatNoticeHost> {
  Timer? _dismissTimer;
  IncomingChatNotice? _notice;

  @override
  void initState() {
    super.initState();
    UnreadChatTracker.instance.incomingNotice.addListener(_onNotice);
  }

  void _onNotice() {
    final next = UnreadChatTracker.instance.incomingNotice.value;
    if (next == null || !mounted) return;
    setState(() => _notice = next);
    _dismissTimer?.cancel();
    _dismissTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _notice = null);
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    UnreadChatTracker.instance.incomingNotice.removeListener(_onNotice);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
    widget.child,
    if (_notice != null)
      Positioned(
        top: MediaQuery.of(context).padding.top + 8,
        left: 12, right: 12,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              setState(() => _notice = null);
              _dismissTimer?.cancel();
              // The message badge remains until the conversation is opened.
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF173B57),
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 5))],
              ),
              child: Row(children: [
                const CircleAvatar(backgroundColor: Colors.white24, child: Icon(Icons.chat_bubble, color: Colors.white, size: 19)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  const Text('New message', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  Text(_notice!.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ])),
                const Icon(Icons.notifications_active_outlined, color: Colors.white),
              ]),
            ),
          ),
        ),
      ),
  ]);
}
