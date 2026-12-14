import 'package:equatable/equatable.dart';

import '../../data/models/doctor_schedule.dart';

enum SettingsStatus { initial, loading, success, failure }

class DoctorSettingsState extends Equatable {
  const DoctorSettingsState({
    this.status = SettingsStatus.initial,
    this.message,
    this.schedules = const [],
    this.saving = false,
  });

  final SettingsStatus status;
  final String? message;
  final List<DoctorSchedule> schedules;
  final bool saving;

  DoctorSettingsState copyWith({
    SettingsStatus? status,
    String? message,
    List<DoctorSchedule>? schedules,
    bool? saving,
  }) {
    return DoctorSettingsState(
      status: status ?? this.status,
      message: message,
      schedules: schedules ?? this.schedules,
      saving: saving ?? this.saving,
    );
  }

  /// الجهات المعتمدة (بتتجاب من الجداول الموجودة)
  List<ProviderAssignment> get assignments {
    final seen = <int>{};
    return [
      for (final s in schedules)
        if (seen.add(s.assignmentId))
          ProviderAssignment(
            assignmentId: s.assignmentId,
            organizationName: s.organizationName,
          ),
    ];
  }

  @override
  List<Object?> get props => [status, message, schedules, saving];
}