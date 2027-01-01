import 'api_dates.dart';

class PatientVisit {
  const PatientVisit({
    required this.dateLabel,
    required this.title,
    this.appointmentId,
  });

  final String dateLabel;
  final String title;
  final String? appointmentId;
}

/// GET /api/v1/providers/patients/:patientId
class PatientDetailsModel {
  const PatientDetailsModel({
    required this.id,
    required this.name,
    required this.patientCode,
    required this.phone,
    required this.email,
    required this.dateOfBirth,
    required this.medicalHistory,
    required this.recentVisits,
    this.gender,
    this.age,
    this.bloodType,
    this.imagePath,
  });

  factory PatientDetailsModel.fromJson(Map<String, dynamic> j) {
    final id = (j['patientId'] ?? '').toString();
    final clean = id.replaceAll('-', '');
    final short = clean.length > 6 ? clean.substring(0, 6) : clean;
    final birth = parseApiDate(j['birthDate']);
    final history = cleanString(j['medicalHistory']);
    final allergies = cleanString(j['allergies']);
    final visits = j['recentVisits'];

    return PatientDetailsModel(
      id: id,
      name: (j['name'] ?? 'Patient').toString(),
      patientCode: '#PT-${short.toUpperCase()}',
      phone: cleanString(j['phone']) ?? 'Not provided',
      email: cleanString(j['email']) ?? 'Not provided',
      dateOfBirth: birth == null ? 'Not provided' : formatDay(birth),
      gender: cleanString(j['gender']),
      age: ageFrom(birth),
      bloodType: cleanString(j['bloodType']),
      imagePath: cleanString(j['profilePictureUrl']),
      medicalHistory: [
        if (history != null) history,
        if (allergies != null) 'Allergies: $allergies',
      ],
      recentVisits: [
        if (visits is List)
          for (final v in visits.whereType<Map>())
            PatientVisit(
              appointmentId: cleanString(v['appointmentId']),
              dateLabel: formatDay(parseApiDate(v['appointmentDate']) ?? DateTime.now()),
              title: (v['serviceName'] ?? 'Visit').toString(),
            ),
      ],
    );
  }

  final String id;
  final String name;
  final String patientCode;
  final String phone;
  final String email;
  final String dateOfBirth;
  final String? gender;
  final int? age;
  final String? bloodType;
  final String? imagePath;
  final List<String> medicalHistory;
  final List<PatientVisit> recentVisits;
}