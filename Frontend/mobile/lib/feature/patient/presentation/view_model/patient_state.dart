import 'package:equatable/equatable.dart';

enum PatientStatus { initial, loading, success, failure }

class PatientState extends Equatable {
  const PatientState({
    this.status = PatientStatus.initial,
    this.message,
  });

  final PatientStatus status;
  final String? message;

  PatientState copyWith({PatientStatus? status, String? message}) {
    return PatientState(
      status: status ?? this.status,
      message: message,
    );
  }

  @override
  List<Object?> get props => [status, message];
}
