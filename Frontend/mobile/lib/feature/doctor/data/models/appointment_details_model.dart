import 'appointment_model.dart';

/// تفاصيل الموعد (للشاشة اللي بتفتح لما تدوسي على كارت الموعد)
class AppointmentDetailsModel {
  const AppointmentDetailsModel({
    required this.id,
    required this.patientName,
    required this.gender,
    required this.age,
    required this.bloodType,
    required this.patientCode,
    required this.status,
    required this.dateLabel,
    required this.timeLabel,
    required this.consultationType,
    required this.reason,
    required this.notes,
    this.imagePath,
  });

  final String id;
  final String patientName;
  final String gender;
  final int age;
  final String bloodType;
  final String patientCode;
  final AppointmentStatus status;
  final String dateLabel;
  final String timeLabel;
  final String consultationType;
  final String reason;
  final String notes;
  final String? imagePath;

factory AppointmentDetailsModel.fromJson(Map<String, dynamic> json) {
  final patientObj = json['patient'] is Map<String, dynamic>
      ? json['patient'] as Map<String, dynamic>
      : null;

  final statusRaw = (json['status'] ?? '').toString().toLowerCase();
  final parsedStatus =
      (statusRaw == 'confirmed' || statusRaw == 'accepted' || statusRaw == 'completed')
          ? AppointmentStatus.confirmed
          : AppointmentStatus.pending;

  return AppointmentDetailsModel(
    patientName: (json['patientName'] ??
            json['patient_name'] ??
            patientObj?['name'] ??
            'Unknown Patient')
        .toString(),
    gender: (json['gender'] ?? patientObj?['gender'] ?? 'N/A').toString(),
    age: _parseInt(json['age'] ?? patientObj?['age'], fallback: 0),
    bloodType: (json['bloodType'] ??
            json['blood_type'] ??
            patientObj?['bloodType'] ??
            patientObj?['blood_type'] ??
            'N/A')
        .toString(),
    patientCode: (json['patientCode'] ??
            json['patient_code'] ??
            json['id'] ??
            json['_id'] ??
            '')
        .toString(),
    imagePath: (json['imagePath'] ??
            json['image_path'] ??
            patientObj?['avatar'] ??
            patientObj?['imagePath'])
        ?.toString(),
    status: parsedStatus,
    dateLabel: (json['dateLabel'] ??
            json['date_label'] ??
            json['date'] ??
            '')
        .toString(),
    timeLabel: (json['timeLabel'] ??
            json['time_label'] ??
            json['time'] ??
            '')
        .toString(),
    consultationType: (json['consultationType'] ??
            json['consultation_type'] ??
            json['type'] ??
            'General consultation')
        .toString(),
    reason: (json['reason'] ?? json['reasonForVisit'] ?? '').toString(),
    notes: (json['notes'] ?? json['patientNotes'] ?? '').toString(), id: '',
  );
}
static int _parseInt(dynamic value, {required int fallback}) {
  if (value is int) return value;
  if (value == null) return fallback;
  return int.tryParse(value.toString()) ?? fallback;
}
}