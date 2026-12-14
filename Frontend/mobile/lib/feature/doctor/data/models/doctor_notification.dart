enum NotificationKind { appointment, reminder, payment, message, report }

/// الباك اند عنده modules/notification بس مش متوصل، فدي داتا تجريبية لحد ما يتوصل.
class DoctorNotification {
  const DoctorNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.timeLabel,
    required this.group,
    this.isRead = false,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String message;
  final String timeLabel; // 10 min ago
  final String group; // Today / Yesterday
  final bool isRead;

  static const samples = [
    DoctorNotification(
      id: '1', kind: NotificationKind.appointment, group: 'Today', timeLabel: '10 min ago',
      title: 'Appointment confirmed',
      message: 'Your appointment with Dr. Sarah Johnson is confirmed.',
    ),
    DoctorNotification(
      id: '2', kind: NotificationKind.reminder, group: 'Today', timeLabel: '30 min ago',
      title: 'Appointment reminder',
      message: 'Your consultation starts in 30 minutes.',
    ),
    DoctorNotification(
      id: '3', kind: NotificationKind.payment, group: 'Today', timeLabel: '1 hour ago',
      title: 'Payment successful',
      message: 'We received your payment of \$50.00.',
    ),
    DoctorNotification(
      id: '4', kind: NotificationKind.message, group: 'Yesterday', timeLabel: 'Yesterday',
      title: 'New message',
      message: 'You have a new message from Dr. Ahmed Ali.',
    ),
    DoctorNotification(
      id: '5', kind: NotificationKind.report, group: 'Yesterday', timeLabel: 'Yesterday',
      title: 'Medical report ready',
      message: 'Your latest health report is ready to view.',
    ),
  ];
}
