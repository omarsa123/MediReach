const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];

/// تاريخ يوم فقط (من غير ساعة) من رد الباك اند (YYYY-MM-DD أو ISO)
DateTime? parseApiDate(Object? raw) {
  final s = (raw ?? '').toString();
  final parsed = DateTime.tryParse(s);
  if (parsed == null) return null;
  if (s.length == 10) return DateTime(parsed.year, parsed.month, parsed.day);
  final local = parsed.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// وقت كامل (createdAt) بتوقيت الجهاز
DateTime? parseApiDateTime(Object? raw) =>
    DateTime.tryParse((raw ?? '').toString())?.toLocal();

int? ageFrom(DateTime? birth) {
  if (birth == null) return null;
  final now = DateTime.now();
  var age = now.year - birth.year;
  if (now.month < birth.month || (now.month == birth.month && now.day < birth.day)) {
    age--;
  }
  return age < 0 ? null : age;
}

/// 24 June 2026
String formatDay(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String relativeTime(DateTime t) {
  final diff = DateTime.now().difference(t);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hour${diff.inHours == 1 ? '' : 's'} ago';
  if (diff.inDays == 1) return 'Yesterday';
  return '${diff.inDays} days ago';
}

String dayGroup(DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  if (diff <= 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return 'Earlier';
}

int toInt(Object? v) => int.tryParse('${v ?? ''}') ?? 0;
double toDouble(Object? v) => double.tryParse('${v ?? ''}') ?? 0;
String? cleanString(Object? v) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? null : s;
}