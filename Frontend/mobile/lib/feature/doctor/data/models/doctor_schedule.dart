import 'package:equatable/equatable.dart';

/// صف من GET /api/v1/providers/schedules
class DoctorSchedule extends Equatable {
  const DoctorSchedule({
    required this.id,
    required this.assignmentId,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.deliveryMode,
    required this.isActive,
    required this.organizationName,
  });

  factory DoctorSchedule.fromJson(Map<String, dynamic> json) {
    String hhmm(Object? v) {
      final s = (v ?? '').toString();
      return s.length >= 5 ? s.substring(0, 5) : s;
    }

    return DoctorSchedule(
      id: (json['scheduleId'] ?? '').toString(),
      assignmentId: int.tryParse('${json['assignmentId']}') ?? 0,
      dayOfWeek: (json['dayOfWeek'] ?? '').toString(),
      startTime: hhmm(json['startTime']),
      endTime: hhmm(json['endTime']),
      deliveryMode: (json['deliveryMode'] ?? '').toString(),
      isActive: json['isActive'] != false,
      organizationName: (json['organizationName'] ?? '').toString(),
    );
  }

  final String id;
  final int assignmentId;
  final String dayOfWeek;
  final String startTime; // HH:mm
  final String endTime; // HH:mm
  final String deliveryMode; // Online / InPerson / HomeVisit
  final bool isActive;
  final String organizationName;

  String get modeLabel => modeLabelOf(deliveryMode);

  static String modeLabelOf(String mode) => switch (mode) {
        'Online' => 'Video consultation',
        'InPerson' => 'Clinic visit',
        'HomeVisit' => 'Home visit',
        _ => mode,
      };

  /// هل الطلب ده نفس الصف (عشان منكررش نفس الجدول)
  bool matches(Map<String, dynamic> request) =>
      assignmentId == request['assignmentId'] &&
      dayOfWeek == request['dayOfWeek'] &&
      startTime == request['startTime'] &&
      endTime == request['endTime'] &&
      deliveryMode == request['deliveryMode'];

  @override
  List<Object?> get props => [id, assignmentId, dayOfWeek, startTime, endTime, deliveryMode, isActive, organizationName];
}

/// الجهة (organization) المعتمدة للدكتور. الباك اند مفيهوش endpoint ليها،
/// فبنجيبها من الجداول اللي اتعملت قبل كده.
class ProviderAssignment extends Equatable {
  const ProviderAssignment({required this.assignmentId, required this.organizationName});

  final int assignmentId;
  final String organizationName;

  @override
  List<Object?> get props => [assignmentId, organizationName];
}