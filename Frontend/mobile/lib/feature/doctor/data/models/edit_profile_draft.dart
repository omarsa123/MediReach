class EditProfileDraft {
  const EditProfileDraft({
    required this.fullName,
    required this.specialty,
    required this.experienceYears,
    required this.hospital,
    required this.consultationFee,
    required this.about,
  });

  final String fullName;
  final String specialty;
  final int? experienceYears;
  final String hospital; // مفيش حقل ليها في الباك اند لسه
  final double? consultationFee; // مفيش حقل ليه في الباك اند لسه
  final String about;

  /// PATCH /api/v1/users/me
  Map<String, dynamic> toUserJson() => {
        if (fullName.isNotEmpty) 'name': fullName,
      };

  /// PATCH /api/v1/providers/profile  (About بتتخزن في qualification)
  Map<String, dynamic> toProviderJson() => {
        if (specialty.isNotEmpty) 'specialization': specialty,
        if (experienceYears != null) 'experienceYears': experienceYears,
        if (about.isNotEmpty) 'qualification': about,
      };
}