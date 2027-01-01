import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/auth/presentation/cubit/auth_cubit.dart';
import 'package:medireach/feature/patient/view_model/patient_cubit.dart';
import '../../../../core/network/api_exceptions.dart';

import '../theme/patient_ui_theme.dart';
import '../widgets/patient_bottom_navigation.dart';
import '../widgets/patient_network_avatar.dart';
import '../widgets/patient_snack_bar.dart';
import 'patient_home_view.dart';
import 'patient_messages_view.dart';
import 'patient_appointments_view.dart';
import 'find_providers_view.dart';

class PatientProfileView extends StatefulWidget {
  const PatientProfileView({super.key});

  @override
  State<PatientProfileView> createState() => _PatientProfileViewState();
}

class _PatientProfileViewState extends State<PatientProfileView> {
  Map<String, dynamic> _profile = {};
  bool _loading = true;
  bool _saving = false;
  bool _changingPhoto = false;
  File? _selectedProfileImage;
  final ImagePicker _imagePicker = ImagePicker();
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await context.read<PatientCubit>().getPatientProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(error, action: 'load');
      });
    }
  }

  Future<void> _changeProfilePicture() async {
    if (_saving || _changingPhoto) return;
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 82,
      );
      if (picked == null || !mounted) return;

      final imageFile = File(picked.path);
      setState(() {
        _selectedProfileImage = imageFile;
        _changingPhoto = true;
      });

      final fileBytes = await imageFile.length();
      if (fileBytes == 0 || fileBytes > 5 * 1024 * 1024) {
        throw StateError('The selected image must be smaller than 5 MB.');
      }

      final userId = _value('userId').trim();
      if (userId.isEmpty) {
        throw StateError('Could not identify your account. Reload your profile and try again.');
      }

      final lowerPath = picked.path.toLowerCase();
      final extension = lowerPath.endsWith('.png')
          ? 'png'
          : lowerPath.endsWith('.webp')
              ? 'webp'
              : 'jpg';
      final contentType = extension == 'png'
          ? 'image/png'
          : extension == 'webp'
              ? 'image/webp'
              : 'image/jpeg';
      final objectPath =
          '$userId/profile_${DateTime.now().millisecondsSinceEpoch}.$extension';

      // Upload the binary image directly to the already-configured Supabase
      // Storage bucket. The existing Backend patient profile endpoint stores
      // the resulting public URL; no Backend changes or new endpoint required.
      final storage = Supabase.instance.client.storage.from('profile-images');
      await storage.upload(
        objectPath,
        imageFile,
        fileOptions: FileOptions(
          cacheControl: '3600',
          upsert: true,
          contentType: contentType,
        ),
      );
      final publicUrl = storage.getPublicUrl(objectPath);

      final updatedPatient = await context.read<PatientCubit>().updatePatientProfile({
        'profilePictureUrl': publicUrl,
      });

      if (!mounted) return;
      setState(() {
        _profile = {
          ..._profile,
          ...updatedPatient,
          'profilePictureUrl': updatedPatient['profilePictureUrl'] ?? publicUrl,
        };
        _selectedProfileImage = null;
        _changingPhoto = false;
      });
      PatientSnackBar.show(
        context,
        message: 'Your profile photo has been updated successfully.',
        type: PatientSnackBarType.success,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _changingPhoto = false;
        _selectedProfileImage = null;
      });
      PatientSnackBar.show(
        context,
        message: _friendlyError(error, action: 'photo'),
        type: PatientSnackBarType.error,
      );
    }
  }

  String _friendlyError(Object error, {required String action}) {
    if (error is NetworkException) {
      return 'We couldn’t connect to the server. Check your internet connection and try again.';
    }
    if (error is UnauthorizedException ||
        (error is ApiException && error.statusCode == 401)) {
      return 'Your session has expired. Please sign in again.';
    }
    if (error is ApiException) {
      final code = (error.code ?? '').toUpperCase();
      if (code.contains('VALIDATION') || error.statusCode == 422 || error.statusCode == 400) {
        return error.message.isNotEmpty
            ? error.message
            : 'Some information is invalid. Review the fields and try again.';
      }
      if (error.statusCode == 403) {
        return 'You don’t have permission to make this change.';
      }
      if (error.statusCode == 404) {
        return action == 'load'
            ? 'Your profile could not be found. Please sign in again.'
            : 'The profile update service could not be found. Please contact support.';
      }
      if (error.statusCode == 409) {
        return error.message.isNotEmpty
            ? error.message
            : 'This information conflicts with an existing account. Check it and try again.';
      }
      final serverMessage = error.message.toLowerCase();
      if (action == 'photo' &&
          (serverMessage.contains('service unavailable') ||
              serverMessage.contains('not available') ||
              code.contains('SERVICE_UNAVAILABLE'))) {
        return 'Photo upload is currently unavailable on the server. Your selected image was not saved. The backend image-upload service needs to be enabled.';
      }
      if (error.statusCode != null && error.statusCode! >= 500) {
        return action == 'photo'
            ? 'The server could not process the photo right now. Your existing profile photo is unchanged. Please try again later.'
            : 'The server is having trouble right now. Please try again in a few minutes.';
      }
      return error.message.isNotEmpty
          ? error.message
          : 'We couldn’t complete this request. Please try again.';
    }
    if (error is StateError) {
      return error.message;
    }
    final rawError = error.toString().toLowerCase();
    if (action == 'photo' &&
        (rawError.contains('row-level security') ||
            rawError.contains('permission denied') ||
            rawError.contains('not authorized') ||
            rawError.contains('bucket not found'))) {
      return 'Image storage is not configured to accept uploads from the app. The profile photo was not saved. Check the profile-images bucket permissions in Supabase Storage.';
    }
    if (error is FormatException) {
      if (error.message.contains('birth date')) {
        return 'Please enter a valid birth date using YYYY-MM-DD.';
      }
      return 'The server returned unexpected profile data. Please try again.';
    }
    return action == 'load'
        ? 'We couldn’t load your profile. Check your connection and try again.'
        : action == 'photo'
            ? 'We couldn’t update your profile photo. Please try again.'
            : 'We couldn’t save your changes. Please check your information and try again.';
  }

  Future<void> _editProfile() async {
    final name = TextEditingController(text: _value('name'));
    final phone = TextEditingController(text: _value('phone'));
    final address = TextEditingController(text: _value('address'));
    final birthDate = TextEditingController(text: _value('birthDate').split('T').first);
    final allergies = TextEditingController(text: _value('allergies'));
    final history = TextEditingController(text: _value('medicalHistory'));
    final bloodTypes = [
      'Unknown', 'A_Positive', 'A_Negative', 'B_Positive', 'B_Negative',
      'AB_Positive', 'AB_Negative', 'O_Positive', 'O_Negative',
    ];
    String bloodType = bloodTypes.contains(_value('bloodType'))
        ? _value('bloodType')
        : 'Unknown';

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .88),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: PatientUiTheme.border, borderRadius: BorderRadius.circular(9)))),
                const SizedBox(height: 18),
                const Text('Edit Profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: PatientUiTheme.text)),
                const SizedBox(height: 16),
                _field(name, 'Full name'),
                _field(phone, 'Phone number', keyboard: TextInputType.phone),
                _field(address, 'Address'),
                _field(birthDate, 'Birth date (YYYY-MM-DD)', hint: '1998-04-21'),
                const SizedBox(height: 8),
                const Text('Blood type', style: TextStyle(color: PatientUiTheme.muted, fontSize: 11)),
                DropdownMenu<String>(
                  key: ValueKey(bloodType),
                  initialSelection: bloodType,
                  expandedInsets: EdgeInsets.zero,
                  menuHeight: 260,
                  requestFocusOnTap: false,
                  textStyle: const TextStyle(color: PatientUiTheme.text, fontSize: 14),
                  inputDecorationTheme: const InputDecorationTheme(
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    border: OutlineInputBorder(),
                  ),
                  dropdownMenuEntries: bloodTypes.map((v) => DropdownMenuEntry<String>(
                    value: v,
                    label: v.replaceAll('_', ' '),
                  )).toList(),
                  onSelected: (value) => setSheetState(() => bloodType = value ?? 'Unknown'),
                ),
                const SizedBox(height: 10),
                _field(allergies, 'Allergies', maxLines: 2),
                _field(history, 'Medical history', maxLines: 3),
                const SizedBox(height: 14),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext, {
                      'name': name.text.trim(),
                      'phone': phone.text.trim(),
                      'address': address.text.trim(),
                      'birthDate': birthDate.text.trim(),
                      'bloodType': bloodType,
                      'allergies': allergies.text.trim(),
                      'medicalHistory': history.text.trim(),
                    }),
                    style: FilledButton.styleFrom(backgroundColor: PatientUiTheme.primary),
                    child: const Text('Save Changes'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    name.dispose();
    phone.dispose();
    address.dispose();
    birthDate.dispose();
    allergies.dispose();
    history.dispose();
    if (result == null || !mounted) return;

    final enteredBirthDate = (result['birthDate'] as String).trim();
    if (enteredBirthDate.isNotEmpty && DateTime.tryParse(enteredBirthDate) == null) {
      PatientSnackBar.show(
        context,
        message: 'Please enter a valid birth date using YYYY-MM-DD.',
        type: PatientSnackBarType.error,
      );
      return;
    }

    setState(() => _saving = true);
    var userDetailsSaved = false;
    try {
      final updatedUser = await context.read<PatientCubit>().updateUserProfile({
        'name': result['name'],
        'phone': result['phone'],
        'address': result['address'],
      });
      userDetailsSaved = true;
      final patientFields = <String, dynamic>{
        'bloodType': result['bloodType'],
        'allergies': result['allergies'],
        'medicalHistory': result['medicalHistory'],
      };
      if (enteredBirthDate.isNotEmpty) {
        patientFields['birthDate'] = enteredBirthDate;
      }
      final updatedPatient = await context.read<PatientCubit>().updatePatientProfile(patientFields);
      if (!mounted) return;
      setState(() {
        // The user endpoint and patient endpoint return different parts of the profile.
        // Merge them instead of replacing the whole profile with the patient response.
        _profile = {
          ..._profile,
          ...updatedUser,
          ...updatedPatient,
        };
        _saving = false;
      });
      PatientSnackBar.show(
        context,
        message: 'Your personal and medical information has been saved.',
        type: PatientSnackBarType.success,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      final message = userDetailsSaved
          ? 'Your contact details were saved, but your medical information could not be updated. Please try saving again.'
          : _friendlyError(error, action: 'save');
      PatientSnackBar.show(context, message: message, type: PatientSnackBarType.error);
    }
  }

  String _value(String key) => (_profile[key] ?? '').toString();

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will need to sign in again to use MediReach.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Sign out',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final navigator = Navigator.of(context);
    await context.read<AuthCubit>().logout();
    if (!mounted) return;
    navigator.pushNamedAndRemoveUntil('/patient_login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final name = _value('name').isEmpty ? 'Patient' : _value('name');
    return Scaffold(
      backgroundColor: PatientUiTheme.background,
      appBar: AppBar(
        title: const Text('My Profile', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Edit profile',
            onPressed: _loading || _saving ? null : _editProfile,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      bottomNavigationBar: PatientBottomNavigation(
        selectedIndex: 4,
        onDestinationSelected: (index) {
          if (index == 4) return;
          if (index == 0) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientHomeView()));
          } else if (index == 1) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const Scaffold(body: FindProvidersView())));
          } else if (index == 2) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientAppointmentsView()));
          } else if (index == 3) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientMessagesView()));
          }
        },
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_outlined, size: 44, color: PatientUiTheme.muted),
                        const SizedBox(height: 10),
                        const Text('Could not load profile', style: TextStyle(fontWeight: FontWeight.w700, color: PatientUiTheme.text)),
                        const SizedBox(height: 6),
                        Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 11)),
                        TextButton(onPressed: _loadProfile, child: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: PatientUiTheme.border),
                      ),
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: _changingPhoto ? null : _changeProfilePicture,
                            child: Stack(
                              children: [
                                _selectedProfileImage != null
                                    ? CircleAvatar(
                                        radius: 44,
                                        backgroundColor: PatientUiTheme.softPrimary,
                                        backgroundImage: FileImage(_selectedProfileImage!),
                                      )
                                    : PatientNetworkAvatar(
                                        radius: 44,
                                        imageUrl: _value('profilePictureUrl'),
                                        backgroundColor: PatientUiTheme.softPrimary,
                                        iconSize: 42,
                                        iconColor: PatientUiTheme.primary,
                                      ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 29,
                                    height: 29,
                                    decoration: BoxDecoration(
                                      color: PatientUiTheme.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2),
                                    ),
                                    child: _changingPhoto
                                        ? const Padding(
                                            padding: EdgeInsets.all(7),
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                          )
                                        : const Icon(Icons.camera_alt_rounded, size: 15, color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 5),
                          TextButton.icon(
                            onPressed: _changingPhoto ? null : _changeProfilePicture,
                            icon: const Icon(Icons.photo_camera_outlined, size: 16),
                            label: const Text('Change photo'),
                          ),
                          const SizedBox(height: 12),
                          Text(name, style: const TextStyle(color: PatientUiTheme.text, fontSize: 19, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(_value('email'), style: const TextStyle(color: PatientUiTheme.muted, fontSize: 12)),
                          const SizedBox(height: 10),
                          const _ProfileTag(label: 'Patient account'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    const _SectionTitle('Personal Information'),
                    const SizedBox(height: 10),
                    _InfoCard(children: [
                      _InfoRow(icon: Icons.person_outline_rounded, label: 'Full name', value: _value('name')),
                      _InfoRow(icon: Icons.phone_outlined, label: 'Phone', value: _value('phone')),
                      _InfoRow(icon: Icons.location_on_outlined, label: 'Address', value: _value('address')),
                      _InfoRow(icon: Icons.cake_outlined, label: 'Birth date', value: _value('birthDate').split('T').first),
                      _InfoRow(icon: Icons.bloodtype_outlined, label: 'Blood type', value: _value('bloodType').replaceAll('_', ' ')),
                      _InfoRow(icon: Icons.healing_outlined, label: 'Allergies', value: _value('allergies')),
                      _InfoRow(icon: Icons.medical_information_outlined, label: 'Medical history', value: _value('medicalHistory')),
                    ]),
                    const SizedBox(height: 26),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _saving || _changingPhoto ? null : _signOut,
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Log out'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                          side: BorderSide(color: Colors.red.shade200),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _field(TextEditingController controller, String label, {String? hint, TextInputType? keyboard, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        decoration: _decoration(hint: hint ?? label),
      ),
    );
  }

  InputDecoration _decoration({String? hint}) => InputDecoration(
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: const Color(0xFFF8FAFA),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: PatientUiTheme.border)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: PatientUiTheme.border)),
  );
}

class _ProfileTag extends StatelessWidget {
  const _ProfileTag({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(color: PatientUiTheme.softPrimary, borderRadius: BorderRadius.circular(30)),
    child: Text(label, style: const TextStyle(color: PatientUiTheme.primaryDark, fontSize: 10, fontWeight: FontWeight.w700)),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Text(title, style: const TextStyle(color: PatientUiTheme.text, fontSize: 15, fontWeight: FontWeight.w800));
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: PatientUiTheme.border)),
    child: Column(children: children),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(children: [
      Icon(icon, color: PatientUiTheme.primary, size: 18),
      const SizedBox(width: 10),
      SizedBox(width: 105, child: Text(label, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 11))),
      Expanded(child: Text(value.isEmpty ? 'Not provided' : value, style: const TextStyle(color: PatientUiTheme.text, fontSize: 11, fontWeight: FontWeight.w600))),
    ]),
  );
}
