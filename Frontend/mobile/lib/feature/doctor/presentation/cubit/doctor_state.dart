import 'package:equatable/equatable.dart';

import '../../data/models/appointment_status.dart';
import '../../data/models/doctor_appointment.dart';
import '../../data/models/doctor_profile.dart';

enum DoctorStatus { initial, loading, success, failure, error }

/// نفس شكل PatientState (status + message)، وزودنا عليه الداتا اللي
/// الداشبورد والمواعيد والتفاصيل بيشاركوها (كلهم من نفس قايمة المواعيد).
class DoctorState extends Equatable {
  const DoctorState({
    this.status = DoctorStatus.initial,
    this.message,
    this.profile,
    this.appointments = const [],
    this.updatingId,
  });

  final DoctorStatus status;
  final String? message;
  final DoctorProfile? profile;
  final List<DoctorAppointment> appointments;

  /// id الموعد اللي بيتغير حالته دلوقتي (عشان نوقف الزراير)
  final String? updatingId;

  bool get hasData => profile != null || appointments.isNotEmpty;

  DoctorState copyWith({
    DoctorStatus? status,
    String? message,
    DoctorProfile? profile,
    List<DoctorAppointment>? appointments,
    String? updatingId,
    bool clearUpdatingId = false,
  }) {
    return DoctorState(
      status: status ?? this.status,
      message: message,
      profile: profile ?? this.profile,
      appointments: appointments ?? this.appointments,
      updatingId: clearUpdatingId ? null : (updatingId ?? this.updatingId),
    );
  }

  // ───────────── داتا جاهزة للشاشات ─────────────

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static int _byStart(DoctorAppointment a, DoctorAppointment b) =>
      a.startDateTime.compareTo(b.startDateTime);

  /// مواعيد النهاردة (من غير الملغي)
  List<DoctorAppointment> get today => appointments
      .where((a) => a.isToday && a.status != AppointmentStatus.cancelled)
      .toList()
    ..sort(_byStart);

  /// مواعيد جاية بعد النهاردة
  List<DoctorAppointment> get upcoming => appointments
      .where((a) => a.date.isAfter(_today) && a.status.isActive)
      .toList()
    ..sort(_byStart);

  List<DoctorAppointment> get completed => appointments
      .where((a) => a.status == AppointmentStatus.completed)
      .toList()
    ..sort((a, b) => _byStart(b, a));

  /// الأقرب للدكتور (النهاردة اللي لسه ماخلصتش + اللي بعدها)
  List<DoctorAppointment> get nextUp => appointments
      .where((a) => !a.date.isBefore(_today) && a.status.isActive)
      .toList()
    ..sort(_byStart);

  int get todayCount => today.length;
  int get todayPatients => today.map((a) => a.patientId).toSet().length;
  double get todayEarnings => today
      .where((a) => a.status == AppointmentStatus.completed)
      .fold(0, (sum, a) => sum + a.price);

  DoctorAppointment? appointmentById(String id) {
    for (final a in appointments) {
      if (a.id == id) return a;
    }
    return null;
  }

  @override
  List<Object?> get props =>
      [status, message, profile, appointments, updatingId];
}
