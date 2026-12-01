class PatientVisit {
  const PatientVisit({required this.dateLabel, required this.title});

  final String dateLabel;
  final String title;
}

/// بيانات المريض اللي الدكتور بيشوفها
class PatientDetailsModel {
  const PatientDetailsModel({
    required this.id,
    required this.name,
    required this.gender,
    required this.age,
    required this.bloodType,
    required this.patientCode,
    required this.phone,
    required this.email,
    required this.dateOfBirth,
    required this.medicalHistory,
    required this.recentVisits,
    this.imagePath,
  });

  final String id;
  final String name;
  final String gender;
  final int age;
  final String bloodType;
  final String patientCode;
  final String phone;
  final String email;
  final String dateOfBirth;
  final List<String> medicalHistory; // مثلاً: أمراض مزمنة، حساسية
  final List<PatientVisit> recentVisits;
  final String? imagePath;

  /// داتا تجريبية مؤقتة، امسحيها بعد الربط النهائي
  static const PatientDetailsModel sample = PatientDetailsModel(
    id: '1',
    name: 'Ahmed Mohamed',
    gender: 'Male',
    age: 32,
    bloodType: 'O+',
    patientCode: 'PAT-101',
    phone: '01012345678',
    email: 'ahmed.mohamed@example.com',
    dateOfBirth: '1994-05-12',
    medicalHistory: ['No chronic conditions'],
    recentVisits: [
      PatientVisit(
        dateLabel: '24 Jun 2026',
        title: 'General consultation',
      ),
    ],
    imagePath: null,
  );

  factory PatientDetailsModel.fromJson(Map<String, dynamic> json) {
    final rawHistory =
        json['medicalHistory'] ?? json['medical_history'] ?? const [];
    final parsedHistory = rawHistory is List
        ? rawHistory.map((e) => e.toString()).toList()
        : <String>[];

    final rawVisits =
        json['recentVisits'] ?? json['recent_visits'] ?? const [];
    final parsedVisits = rawVisits is List
        ? rawVisits.whereType().map((v) {
            return PatientVisit(
              dateLabel: (v['dateLabel'] ?? v['date_label'] ?? v['date'] ?? '')
                  .toString(),
              title: (v['title'] ?? v['reason'] ?? v['type'] ?? 'Visit')
                  .toString(),
            );
          }).toList()
        : <PatientVisit>[];

    final resolvedId = (json['id'] ?? json['_id'] ?? '').toString();

    return PatientDetailsModel(
      id: resolvedId,
      name: (json['name'] ?? json['fullName'] ?? 'Unknown Patient').toString(),
      gender: (json['gender'] ?? 'N/A').toString(),
      age: _parseInt(json['age'], fallback: 0),
      bloodType:
          (json['bloodType'] ?? json['blood_type'] ?? 'N/A').toString(),
      patientCode: (json['patientCode'] ??
              json['patient_code'] ??
              resolvedId)
          .toString(),
      imagePath:
          (json['imagePath'] ?? json['image_path'] ?? json['avatar'])?.toString(),
      phone: (json['phone'] ?? json['phoneNumber'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      dateOfBirth:
          (json['dateOfBirth'] ?? json['date_of_birth'] ?? '').toString(),
      medicalHistory: parsedHistory,
      recentVisits: parsedVisits,
    );
  }

  static int _parseInt(dynamic value, {required int fallback}) {
    if (value is int) return value;
    if (value == null) return fallback;
    return int.tryParse(value.toString()) ?? fallback;
  }
}