import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/doctor_notification.dart';
import '../../widgets/notification_tile.dart';
import '../../widgets/screen_header.dart';

class DoctorNotificationsView extends StatefulWidget {
  const DoctorNotificationsView({
    super.key,
    this.notifications = DoctorNotification.samples, // TODO: من الـ API
  });

  final List<DoctorNotification> notifications;

  @override
  State<DoctorNotificationsView> createState() =>
      _DoctorNotificationsViewState();
}

class _DoctorNotificationsViewState extends State<DoctorNotificationsView> {
  final Set<String> _read = {};

  void _markAllRead() {
    // TODO: PATCH على الباك اند (notifications/read-all) لما يتوصل
    setState(() => _read.addAll(widget.notifications.map((n) => n.id)));
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.notifications;
    final children = <Widget>[];
    String? lastGroup;

    for (var i = 0; i < items.length; i++) {
      final n = items[i];
      if (n.group != lastGroup) {
        children.add(Padding(
          padding: EdgeInsets.only(top: lastGroup == null ? 0 : 18, bottom: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                n.group,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dashTitle,
                ),
              ),
              if (lastGroup == null)
                TextButton(
                  onPressed: _markAllRead,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.dashAccent,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Mark all as read',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
        ));
        lastGroup = n.group;
      }

      children.add(NotificationTile(
        notification: DoctorNotification(
          id: n.id,
          kind: n.kind,
          title: n.title,
          message: n.message,
          timeLabel: n.timeLabel,
          group: n.group,
          isRead: n.isRead || _read.contains(n.id),
        ),
        onTap: () => setState(() => _read.add(n.id)),
      ));

      final nextSameGroup = i + 1 < items.length && items[i + 1].group == n.group;
      if (nextSameGroup) {
        children.add(const Divider(height: 1, color: AppColors.dashBorder));
      }
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            const ScreenHeader(title: 'Notifications', showBell: false),
            const SizedBox(height: 20),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(
                  child: Text('No notifications yet',
                      style: TextStyle(fontSize: 14, color: AppColors.dashText)),
                ),
              )
            else
              ...children,
          ],
        ),
      ),
    );
  }
}
