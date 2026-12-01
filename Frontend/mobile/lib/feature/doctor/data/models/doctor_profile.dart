/// بيانات الدكتور من GET /api/v1/providers/profile
class DoctorProfile {
  const DoctorProfile({
    required this.name,
    required this.providerType,
    this.specialization,
    this.imageUrl,
    this.verificationStatus,
  });

  factory DoctorProfile.fromJson(Map<String, dynamic> json) {
    final image =
        (json['profilePictureUrl'] ?? json['userProfilePicture'])?.toString();
    return DoctorProfile(
      name: (json['name'] ?? '').toString(),
      providerType: (json['providerType'] ?? 'Doctor').toString(),
      specialization: json['specialization']?.toString(),
      imageUrl: (image == null || image.isEmpty) ? null : image,
      verificationStatus: json['verificationStatus']?.toString(),
    );
  }

  final String name;
  final String providerType; // Doctor / Nurse / Physiotherapist / LabSpecialist
  final String? specialization;
  final String? imageUrl;
  final String? verificationStatus;

  String get displayName =>
      providerType == 'Doctor' && !name.toLowerCase().startsWith('dr')
          ? 'Dr. $name'
          : name;
}
