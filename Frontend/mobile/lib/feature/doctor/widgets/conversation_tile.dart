import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../data/models/conversation_preview.dart';
import 'user_avatar.dart';

class ConversationTile extends StatelessWidget {
  const ConversationTile({super.key, required this.conversation, required this.onTap});

  final ConversationPreview conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = conversation;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.dashBorder)),
        ),
        child: Row(
          children: [
            UserAvatar(imagePath: c.imagePath, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.dashTitle,
                          ),
                        ),
                      ),
                      Text(c.timeLabel,
                          style: const TextStyle(
                              fontSize: 10, color: AppColors.dashLabel)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    c.lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.dashText),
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
