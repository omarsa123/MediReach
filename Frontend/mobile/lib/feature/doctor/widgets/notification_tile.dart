import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../data/models/doctor_notification.dart';

class NotificationTile extends StatelessWidget {
  const NotificationTile({super.key, required this.notification, this.onTap});

  final DoctorNotification notification;
  final VoidCallback? onTap;

  IconData get _icon => switch (notification.kind) {
        NotificationKind.appointment => Icons.event_available_outlined,
        NotificationKind.reminder => Icons.access_time,
        NotificationKind.payment => Icons.credit_card_outlined,
        NotificationKind.message => Icons.chat_bubble_outline,
        NotificationKind.report => Icons.description_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final n = notification;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(_icon, size: 24, color: AppColors.dashAccent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700,
                      color: AppColors.dashTitle,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(n.message,
                      style: const TextStyle(
                          fontSize: 13, height: 1.4, color: AppColors.dashMuted)),
                  const SizedBox(height: 4),
                  Text(n.timeLabel,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.dashLabel)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
