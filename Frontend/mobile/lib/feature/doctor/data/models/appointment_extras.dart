import 'api_dates.dart';

/// تفاصيل زيادة من GET /api/v1/providers/appointments/:id
class AppointmentExtras {
  const AppointmentExtras({
    this.email,
    this.birthDate,
    this.allergies,
    this.medicalHistory,
  });

  factory AppointmentExtras.fromJson(Map<String, dynamic> j) => AppointmentExtras(
        email: cleanString(j['patientEmail']),
        birthDate: parseApiDate(j['patientBirthDate']),
        allergies: cleanString(j['patientAllergies']),
        medicalHistory: cleanString(j['patientMedicalHistory']),
      );

  final String? email;
  final DateTime? birthDate;
  final String? allergies;
  final String? medicalHistory;

  int? get age => ageFrom(birthDate);
}