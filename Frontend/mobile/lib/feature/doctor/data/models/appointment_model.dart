import 'appointment_status.dart';
import 'doctor_appointment.dart';

export 'appointment_status.dart';

/// الموديل اللي بيعرضه AppointmentCard (متحول من بيانات الـ API)
class AppointmentModel {
  const AppointmentModel({
    required this.id,
    required this.patientName,
    required this.type,
    required this.durationMinutes,
    required this.dateLabel,
    required this.status,
    this.imagePath,
  });

  factory AppointmentModel.fromAppointment(DoctorAppointment a) {
    return AppointmentModel(
      id: a.id,
      patientName: a.patientName,
      type: a.typeLabel,
      durationMinutes: a.durationMinutes,
      dateLabel: a.shortDateLabel,
      status: a.status,
    );
  }

  final String id;
  final String patientName;
  final String type;
  final int durationMinutes;
  final String dateLabel;
  final AppointmentStatus status;
  final String? imagePath;
}
