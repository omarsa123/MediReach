import 'package:flutter/material.dart';
import 'package:medireach/feature/doctor/widgets/screen_header.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/prescription_draft.dart';
import '../../widgets/doctor_form_field.dart';
import '../../widgets/filled_action_button.dart';
import '../../widgets/outlined_action_button.dart';

class _MedicationForm {
  final name = TextEditingController();
  final dosage = TextEditingController();
  final duration = TextEditingController();
  String? frequency;

  void dispose() {
    name.dispose();
    dosage.dispose();
    duration.dispose();
  }
}

class WritePrescriptionView extends StatefulWidget {
  const WritePrescriptionView({
    super.key,
    required this.patientName,
    this.appointmentId,
    this.onSave,
  });

  final String patientName;
  final String? appointmentId;

  /// بتبعت الروشتة للـ API وبترجّع null لو نجح أو رسالة الخطأ لو فشل
  final Future<String?> Function(PrescriptionDraft draft)? onSave;

  @override
  State<WritePrescriptionView> createState() => _WritePrescriptionViewState();
}

class _WritePrescriptionViewState extends State<WritePrescriptionView> {
  final _formKey = GlobalKey<FormState>();
  final _instructions = TextEditingController();
  final List<_MedicationForm> _meds = [_MedicationForm()];
  bool _saving = false;

  static const _frequencies = [
    'Once daily',
    'Twice daily',
    'Three times daily',
    'Every 8 hours',
    'As needed',
  ];

  @override
  void dispose() {
    _instructions.dispose();
    for (final m in _meds) {
      m.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'This field is required' : null;

  void _addMedication() => setState(() => _meds.add(_MedicationForm()));

  void _removeMedication(int i) {
    final removed = _meds[i];
    setState(() => _meds.removeAt(i));
    // بنقفل الـ controllers بعد ما الـ UI يتبني من غير الحقول دي
    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final draft = PrescriptionDraft(
      appointmentId: widget.appointmentId,
      instructions: _instructions.text,
      medications: [
        for (final m in _meds)
          MedicationItem(
            name: m.name.text.trim(),
            dosage: m.dosage.text.trim(),
            frequency: m.frequency ?? '',
            duration: m.duration.text.trim(),
          ),
      ],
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
    messenger.showSnackBar(const SnackBar(content: Text('Prescription saved')));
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
                    const ScreenHeader(title: 'Write prescription'),
                    const SizedBox(height: 20),
                    DoctorFormField(
                      label: 'Patient',
                      hint: widget.patientName,
                      initialValue: widget.patientName,
                      icon: Icons.person_outline,
                      readOnly: true,
                      suffix: const Icon(Icons.keyboard_arrow_down,
                          color: AppColors.dashMuted),
                    ),
                    for (var i = 0; i < _meds.length; i++) ...[
                      const SizedBox(height: 16),
                      if (_meds.length > 1)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Text(
                                'Medication ${i + 1}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.dashTitle,
                                ),
                              ),
                              const Spacer(),
                              if (i > 0)
                                IconButton(
                                  onPressed: () => _removeMedication(i),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  icon: const Icon(Icons.delete_outline,
                                      size: 20, color: AppColors.dashDanger),
                                ),
                            ],
                          ),
                        ),
                      DoctorFormField(
                        key: ObjectKey(_meds[i].name),
                        label: 'Medication name',
                        hint: 'Enter medication name',
                        icon: Icons.medication_outlined,
                        controller: _meds[i].name,
                        validator: _required,
                      ),
                      const SizedBox(height: 16),
                      DoctorFormField(
                        key: ObjectKey(_meds[i].dosage),
                        label: 'Dosage',
                        hint: 'e.g. 500 mg',
                        controller: _meds[i].dosage,
                        validator: _required,
                      ),
                      const SizedBox(height: 16),
                      DoctorDropdownField(
                        key: ObjectKey(_meds[i]),
                        label: 'Frequency',
                        hint: 'Select frequency',
                        items: _frequencies,
                        value: _meds[i].frequency,
                        onChanged: (v) =>
                            setState(() => _meds[i].frequency = v),
                        validator: (v) => v == null ? 'Select frequency' : null,
                      ),
                      const SizedBox(height: 16),
                      DoctorFormField(
                        key: ObjectKey(_meds[i].duration),
                        label: 'Duration',
                        hint: 'e.g. 7 days',
                        icon: Icons.calendar_today_outlined,
                        controller: _meds[i].duration,
                        validator: _required,
                      ),
                    ],
                    const SizedBox(height: 20),
                    DoctorTextArea(
                      label: 'Instructions',
                      hint: 'Add medication instructions...',
                      controller: _instructions,
                    ),
                    const SizedBox(height: 20),
                    OutlinedActionButton(
                      label: 'Add medication',
                      icon: Icons.add,
                      onTap: _addMedication,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: FilledActionButton(
                  label: _saving ? 'Saving…' : 'Save prescription',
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
