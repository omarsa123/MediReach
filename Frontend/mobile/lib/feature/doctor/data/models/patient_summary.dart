import 'api_dates.dart';

/// صف من GET /api/v1/providers/patients
class PatientSummary {
  const PatientSummary({
    required this.id,
    required this.name,
    required this.appointmentCount,
    this.phone,
    this.email,
    this.gender,
    this.bloodType,
    this.birthDate,
    this.lastVisit,
  });

  factory PatientSummary.fromJson(Map<String, dynamic> j) => PatientSummary(
        id: (j['patientId'] ?? '').toString(),
        name: (j['name'] ?? 'Patient').toString(),
        appointmentCount: toInt(j['appointmentCount']),
        phone: cleanString(j['phone']),
        email: cleanString(j['email']),
        gender: cleanString(j['gender']),
        bloodType: cleanString(j['bloodType']),
        birthDate: parseApiDate(j['birthDate']),
        lastVisit: parseApiDate(j['lastAppointmentDate']),
      );

  final String id;
  final String name;
  final int appointmentCount;
  final String? phone;
  final String? email;
  final String? gender;
  final String? bloodType;
  final DateTime? birthDate;
  final DateTime? lastVisit;

  int? get age => ageFrom(birthDate);

  String get subtitle => [
        if (gender != null) gender!,
        if (age != null) '$age yrs',
        if (bloodType != null) bloodType!,
      ].join(' · ');
}