import 'api_dates.dart';

enum NotificationKind { appointment, reminder, payment, message, report }

/// صف من GET /api/v1/notifications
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

  factory DoctorNotification.fromJson(Map<String, dynamic> j) {
    final created = parseApiDateTime(j['createdAt']) ?? DateTime.now();
    final type = (j['type'] ?? '').toString().toLowerCase();

    final kind = type.contains('payment')
        ? NotificationKind.payment
        : (type.contains('message') || type.contains('chat'))
            ? NotificationKind.message
            : type.contains('remind')
                ? NotificationKind.reminder
                : (type.contains('report') || type.contains('prescription') || type.contains('note'))
                    ? NotificationKind.report
                    : NotificationKind.appointment;

    return DoctorNotification(
      id: (j['notificationId'] ?? '').toString(),
      kind: kind,
      title: (j['title'] ?? 'Notification').toString(),
      message: (j['message'] ?? '').toString(),
      timeLabel: relativeTime(created),
      group: dayGroup(created),
      isRead: j['isRead'] == true,
    );
  }

  final String id;
  final NotificationKind kind;
  final String title;
  final String message;
  final String timeLabel;
  final String group; // Today / Yesterday / Earlier
  final bool isRead;

  DoctorNotification copyWith({bool? isRead}) => DoctorNotification(
        id: id,
        kind: kind,
        title: title,
        message: message,
        timeLabel: timeLabel,
        group: group,
        isRead: isRead ?? this.isRead,
      );
}