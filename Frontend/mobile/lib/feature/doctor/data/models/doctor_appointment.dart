import 'package:equatable/equatable.dart';
//import '../../../../feature/doctor/data/models/appointment_model.dart';

import 'appointment_status.dart';

/// موعد من GET /api/v1/providers/appointments
class DoctorAppointment extends Equatable {
  const DoctorAppointment({
    required this.id,
    required this.patientId,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.status,
    required this.price,
    required this.deliveryMode,
    required this.serviceName,
    required this.patientName,
    this.visitAddress,
    this.visitNotes,
    this.patientPhone,
    this.patientGender,
    this.patientBloodType,
  });

  final String id;
  final String patientId;
  final DateTime date; // اليوم فقط (من غير ساعة)
  final String startTime; // HH:mm
  final String endTime; // HH:mm
  final AppointmentStatus status;
  final double price;
  final String deliveryMode; // Online / InPerson / HomeVisit
  final String serviceName;
  final String patientName;
  final String? visitAddress;
  final String? visitNotes;
  final String? patientPhone;
  final String? patientGender;
  final String? patientBloodType;

  factory DoctorAppointment.fromJson(Map<String, dynamic> json) {
    return DoctorAppointment(
      id: (json['appointmentId'] ?? json['id'] ?? '').toString(),
      patientId: (json['patientId'] ?? '').toString(),
      date: _parseDate(json['appointmentDate']),
      startTime: _hhmm(json['startTime']),
      endTime: _hhmm(json['endTime']),
      status: appointmentStatusFromApi(json['status']),
      price: num.tryParse('${json['priceAtBooking'] ?? 0}')?.toDouble() ?? 0,
      deliveryMode: (json['deliveryMode'] ?? '').toString(),
      serviceName: (json['serviceName'] ?? 'Consultation').toString(),
      patientName: (json['patientName'] ?? 'Patient').toString(),
      visitAddress: _clean(json['visitAddress']),
      visitNotes: _clean(json['visitNotes']),
      patientPhone: _clean(json['patientPhone']),
      patientGender: _clean(json['patientGender']),
      patientBloodType: _clean(json['patientBloodType']),
    );
  }

  DoctorAppointment copyWith({AppointmentStatus? status}) {
    return DoctorAppointment(
      id: id,
      patientId: patientId,
      date: date,
      startTime: startTime,
      endTime: endTime,
      status: status ?? this.status,
      price: price,
      deliveryMode: deliveryMode,
      serviceName: serviceName,
      patientName: patientName,
      visitAddress: visitAddress,
      visitNotes: visitNotes,
      patientPhone: patientPhone,
      patientGender: patientGender,
      patientBloodType: patientBloodType,
    );
  }

  // ───────────── getters للعرض ─────────────

  bool get isOnline => deliveryMode.toLowerCase() == 'online';
  bool get isHomeVisit => deliveryMode.toLowerCase() == 'homevisit';

  String get typeLabel {
    if (isOnline) return 'Video consultation';
    if (isHomeVisit) return 'Home visit';
    if (deliveryMode.toLowerCase() == 'inperson') return 'Clinic visit';
    return serviceName;
  }

  /// كود مختصر للمريض بدل الـ id الطويل
  String get patientCode {
    final clean = patientId.replaceAll('-', '');
    final short = clean.length > 6 ? clean.substring(0, 6) : clean;
    return '#PT-${short.toUpperCase()}';
  }

  DateTime get startDateTime => _at(startTime);
  DateTime get endDateTime => _at(endTime);

  DateTime _at(String hhmm) {
    final p = hhmm.split(':');
    final h = int.tryParse(p.first) ?? 0;
    final m = p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0;
    return DateTime(date.year, date.month, date.day, h, m);
  }

  int get durationMinutes {
    final d = endDateTime.difference(startDateTime).inMinutes;
    return d > 0 ? d : 30;
  }

  bool get isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  /// زرار Start consultation يتفتح قبل الميعاد بـ 5 دقايق
  bool get canStartNow =>
      status == AppointmentStatus.confirmed &&
      DateTime.now().isAfter(
        startDateTime.subtract(const Duration(minutes: 5)),
      );

  String get timeLabel => '${_to12(startTime)} – ${_to12(endTime)}';
  String get dateLabel => longDate(date, withYear: true);
  String get shortDateLabel =>
      '${date.day} ${_months[date.month - 1].substring(0, 3)} ${date.year} · ${_to12(startTime)}';

  @override
  List<Object?> get props => [
    id,
    patientId,
    date,
    startTime,
    endTime,
    status,
    price,
    deliveryMode,
    serviceName,
    patientName,
    visitAddress,
    visitNotes,
    patientPhone,
    patientGender,
    patientBloodType,
  ];

  // ───────────── helpers ─────────────

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  /// مثلاً: Wednesday, 24 June
  static String longDate(DateTime d, {bool withYear = false}) {
    final base = '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';
    return withYear ? '$base ${d.year}' : base;
  }

  static String? _clean(Object? v) {
    final s = v?.toString().trim() ?? '';
    return s.isEmpty ? null : s;
  }

  static String _hhmm(Object? raw) {
    final s = (raw ?? '').toString();
    return s.length >= 5 ? s.substring(0, 5) : '00:00';
  }

  static String _to12(String hhmm) {
    final p = hhmm.split(':');
    final h = int.tryParse(p.first) ?? 0;
    final m = p.length > 1 ? p[1] : '00';
    final suffix = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:$m $suffix';
  }

  /// لو السيرفر رجّع التاريخ ISO بالـ UTC بنحوله لتوقيت الجهاز ونحتفظ باليوم بس
  static DateTime _parseDate(Object? raw) {
    final s = (raw ?? '').toString();
    final parsed = DateTime.tryParse(s);
    if (parsed == null) return DateTime.now();
    if (s.length == 10) return DateTime(parsed.year, parsed.month, parsed.day);
    final local = parsed.toLocal();
    return DateTime(local.year, local.month, local.day);
  }
}
