/// بيانات الدكتور من GET /api/v1/providers/profile
class DoctorProfile {
  const DoctorProfile({
    required this.name,
    required this.providerType,
    this.specialization,
    this.imageUrl,
    this.verificationStatus,
    this.experienceYears,
    this.qualification,
    this.phone,
    this.address,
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
      experienceYears: int.tryParse('${json['experienceYears'] ?? ''}'),
      qualification: json['qualification']?.toString(),
      phone: json['phone']?.toString(),
      address: json['address']?.toString(),
    );
  }

  final String name;
  final String providerType; // Doctor / Nurse / Physiotherapist / LabSpecialist
  final String? specialization;
  final String? imageUrl;
  final String? verificationStatus;
  final int? experienceYears;
  final String? qualification;
  final String? phone;
  final String? address;

  String get displayName =>
      providerType == 'Doctor' && !name.toLowerCase().startsWith('dr')
          ? 'Dr. $name'
          : name;
}
