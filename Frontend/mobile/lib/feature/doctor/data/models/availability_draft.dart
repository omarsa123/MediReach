import 'package:flutter/material.dart';

class AvailabilityDraft {
  const AvailabilityDraft({
    required this.assignmentId,
    required this.deliveryMode,
    required this.dates,
    required this.from,
    required this.to,
    required this.durationMinutes,
    required this.repeatWeekly,
  });

  final int assignmentId; // الجهة المعتمدة
  final String deliveryMode; // Online / InPerson / HomeVisit
  final Set<DateTime> dates; // الأيام اللي اختارتيها (من غير ساعة)
  final TimeOfDay from;
  final TimeOfDay to;
  final int durationMinutes; // الباك اند لسه مفيهوش مدة للكشف
  final bool repeatWeekly; // الجدول في الباك اند أسبوعي دايماً

  static const _weekdays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];

  static String _hhmm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// POST /api/v1/providers/schedules: طلب لكل يوم أسبوع مختلف في التواريخ المختارة
  List<Map<String, dynamic>> toScheduleRequests() {
    final days = dates.map((d) => d.weekday).toSet().toList()..sort();
    return [
      for (final d in days)
        {
          'assignmentId': assignmentId,
          'dayOfWeek': _weekdays[d - 1],
          'startTime': _hhmm(from),
          'endTime': _hhmm(to),
          'deliveryMode': deliveryMode,
        },
    ];
  }
}