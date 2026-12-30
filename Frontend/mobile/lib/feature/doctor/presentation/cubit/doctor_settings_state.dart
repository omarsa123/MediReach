import 'package:equatable/equatable.dart';

import '../../data/models/doctor_schedule.dart';

enum SettingsStatus { initial, loading, success, failure }

class DoctorSettingsState extends Equatable {
  const DoctorSettingsState({
    this.status = SettingsStatus.initial,
    this.message,
    this.schedules = const [],
    this.assignments = const [],
    this.saving = false,
  });

  final SettingsStatus status;
  final String? message;
  final List<DoctorSchedule> schedules;
  final List<ProviderAssignment> assignments; // الجهات المعتمدة من الباك اند
  final bool saving;

  DoctorSettingsState copyWith({
    SettingsStatus? status,
    String? message,
    List<DoctorSchedule>? schedules,
    List<ProviderAssignment>? assignments,
    bool? saving,
  }) {
    return DoctorSettingsState(
      status: status ?? this.status,
      message: message,
      schedules: schedules ?? this.schedules,
      assignments: assignments ?? this.assignments,
      saving: saving ?? this.saving,
    );
  }

  @override
  List<Object?> get props => [status, message, schedules, assignments, saving];
}