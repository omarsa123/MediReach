import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../chat/data/services/unread_chat_tracker.dart';
import '../data/models/conversation_preview.dart';
import 'user_avatar.dart';

class ConversationTile extends StatelessWidget {
  const ConversationTile({super.key, required this.conversation, required this.onTap});

  final ConversationPreview conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = conversation;
    return ValueListenableBuilder<Map<String, int>>(
      valueListenable: UnreadChatTracker.instance.unreadByAppointment,
      builder: (_, unread, __) {
        final count = unread[c.id] ?? c.unreadCount;
        final hasUnread = count > 0;
        return InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            decoration: BoxDecoration(
              color: hasUnread ? const Color(0xFFF0FAF8) : Colors.transparent,
              border: const Border(bottom: BorderSide(color: AppColors.dashBorder)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(children: [
              UserAvatar(imagePath: c.imagePath, size: 48),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontWeight: hasUnread ? FontWeight.w800 : FontWeight.w700, color: AppColors.dashTitle))),
                  Text(c.timeLabel, style: const TextStyle(fontSize: 10, color: AppColors.dashLabel)),
                ]),
                const SizedBox(height: 4),
                Text(c.lastMessage, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: hasUnread ? FontWeight.w700 : FontWeight.normal, color: AppColors.dashText)),
              ])),
              if (hasUnread) ...[
                const SizedBox(width: 10),
                Container(width: 23, height: 23, alignment: Alignment.center,
                  decoration: const BoxDecoration(color: Color(0xFFE53935), shape: BoxShape.circle),
                  child: Text(count > 99 ? '99+' : '$count', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))),
              ],
            ]),
          ),
        );
      },
    );
  }
}
