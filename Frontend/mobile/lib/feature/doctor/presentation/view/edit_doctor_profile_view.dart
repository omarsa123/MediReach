import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/doctor_profile.dart';
import '../../data/models/edit_profile_draft.dart';
import '../../widgets/doctor_form_field.dart';
import '../../widgets/filled_action_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/user_avatar.dart';
import 'doctor_routes.dart';

class EditDoctorProfileView extends StatefulWidget {
  const EditDoctorProfileView({super.key, this.profile, this.onSave});

  final DoctorProfile? profile;

  /// بتبعت التعديل للـ API وبترجّع null لو نجح أو رسالة الخطأ لو فشل
  final Future<String?> Function(EditProfileDraft draft)? onSave;

  @override
  State<EditDoctorProfileView> createState() => _EditDoctorProfileViewState();
}

class _EditDoctorProfileViewState extends State<EditDoctorProfileView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _experience;
  final _hospital = TextEditingController();
  final _fee = TextEditingController();
  late final TextEditingController _about;
  String? _specialty;
  bool _saving = false;

  static const _baseSpecialties = [
    'Cardiology',
    'Dermatology',
    'Neurology',
    'Pediatrics',
    'Orthopedics',
    'Dentistry',
    'General practice',
  ];

  List<String> get _specialties {
    final current = widget.profile?.specialization;
    if (current != null && current.isNotEmpty && !_baseSpecialties.contains(current)) {
      return [current, ..._baseSpecialties];
    }
    return _baseSpecialties;
  }

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _name = TextEditingController(text: p?.name ?? '');
    _experience = TextEditingController(
        text: p?.experienceYears == null ? '' : '${p!.experienceYears}');
    _specialty = (p?.specialization?.isNotEmpty ?? false) ? p!.specialization : null;
    _about = TextEditingController(text: p?.qualification ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _experience.dispose();
    _hospital.dispose();
    _fee.dispose();
    _about.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'This field is required' : null;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final draft = EditProfileDraft(
      fullName: _name.text.trim(),
      specialty: _specialty ?? '',
      experienceYears: int.tryParse(_experience.text.trim()),
      hospital: _hospital.text.trim(),
      consultationFee: double.tryParse(_fee.text.trim()),
      about: _about.text.trim(),
    );

    setState(() => _saving = true);
    final error = await widget.onSave?.call(draft);
    if (!mounted) return;
    setState(() => _saving = false);

    final messenger = ScaffoldMessenger.of(context);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    messenger.showSnackBar(const SnackBar(content: Text('Profile updated')));
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  children: [
                    ScreenHeader(
                      title: 'Edit profile',
                      onBellTap: () => DoctorRoutes.notifications(context),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        UserAvatar(imagePath: widget.profile?.imageUrl, size: 64),
                        const SizedBox(width: 16),
                        TextButton(
                          onPressed: () {
                            // TODO: image_picker + رفع الصورة، وبعدين PATCH profilePictureUrl
                          },
                          child: const Text(
                            'Change profile photo',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.dashAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    DoctorFormField(
                      label: 'Full name',
                      hint: 'Dr. Sarah Johnson',
                      icon: Icons.person_outline,
                      controller: _name,
                      validator: _required,
                    ),
                    const SizedBox(height: 16),
                    DoctorDropdownField(
                      label: 'Specialty',
                      hint: 'Select specialty',
                      icon: Icons.medical_services_outlined,
                      items: _specialties,
                      value: _specialty,
                      onChanged: (v) => setState(() => _specialty = v),
                      validator: (v) => v == null ? 'Select a specialty' : null,
                    ),
                    const SizedBox(height: 16),
                    DoctorFormField(
                      label: 'Experience',
                      hint: 'Years of experience',
                      icon: Icons.work_outline,
                      controller: _experience,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 16),
                    DoctorFormField(
                      label: 'Hospital / clinic',
                      hint: 'City Hospital',
                      icon: Icons.apartment_outlined,
                      controller: _hospital,
                    ),
                    const SizedBox(height: 16),
                    DoctorFormField(
                      label: 'Consultation fee',
                      hint: 'EGP 300',
                      icon: Icons.account_balance_wallet_outlined,
                      controller: _fee,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                    const SizedBox(height: 16),
                    DoctorFormField(
                      label: 'About',
                      hint: 'Tell patients about your experience',
                      controller: _about,
                      minLines: 3,
                      maxLines: 6,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: FilledActionButton(
                  label: _saving ? 'Saving…' : 'Save changes',
                  onTap: _saving ? null : _save,
                  backgroundColor: AppColors.dashAccent,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}