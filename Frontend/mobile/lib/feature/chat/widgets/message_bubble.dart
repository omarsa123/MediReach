import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../data/models/chat_message_model.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.isMine;
    final fg = mine ? Colors.white : AppColors.dashTitle;

    return Column(
      crossAxisAlignment:
          mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.72,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: mine ? AppColors.dashAccent : AppColors.dashStatBg,
              border: mine ? null : Border.all(color: AppColors.dashBorder),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(mine ? 16 : 4),
                bottomRight: Radius.circular(mine ? 4 : 16),
              ),
            ),
            child: message.attachmentName != null
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.description_outlined, size: 18, color: fg),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          message.attachmentName!,
                          style: TextStyle(fontSize: 13, color: fg),
                        ),
                      ),
                    ],
                  )
                : Text(
                    message.text ?? '',
                    style: TextStyle(fontSize: 13, height: 1.5, color: fg),
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          message.timeLabel,
          style: const TextStyle(fontSize: 11, color: AppColors.dashText),
        ),
      ],
    );
  }
}