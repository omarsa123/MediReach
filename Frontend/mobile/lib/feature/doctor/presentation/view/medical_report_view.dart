import 'package:flutter/material.dart';
import 'package:medireach/feature/doctor/widgets/screen_header.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/medical_report_draft.dart';
import '../../widgets/doctor_form_field.dart';
import '../../widgets/filled_action_button.dart';
import '../../widgets/outlined_action_button.dart';

class MedicalReportView extends StatefulWidget {
  const MedicalReportView({
    super.key,
    required this.patientName,
    this.appointmentId,
    this.onSave,
    this.onDownloadPdf,
  });

  final String patientName;
  final String? appointmentId;

  /// بتبعت التقرير للـ API وبترجّع null لو نجح أو رسالة الخطأ لو فشل
  final Future<String?> Function(MedicalReportDraft draft)? onSave;
  final VoidCallback? onDownloadPdf; // TODO: package pdf

  @override
  State<MedicalReportView> createState() => _MedicalReportViewState();
}

class _MedicalReportViewState extends State<MedicalReportView> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _diagnosis = TextEditingController();
  final _symptoms = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _diagnosis.dispose();
    _symptoms.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'This field is required' : null;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final draft = MedicalReportDraft(
      appointmentId: widget.appointmentId,
      title: _title.text.trim(),
      diagnosis: _diagnosis.text.trim(),
      symptoms: _symptoms.text,
      notes: _notes.text,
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
    messenger
        .showSnackBar(const SnackBar(content: Text('Medical report saved')));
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
                    const ScreenHeader(title: 'Medical report'),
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
                    const SizedBox(height: 16),
                    DoctorFormField(
                      label: 'Report title',
                      hint: 'Enter report title',
                      icon: Icons.description_outlined,
                      controller: _title,
                      validator: _required,
                    ),
                    const SizedBox(height: 16),
                    DoctorFormField(
                      label: 'Diagnosis',
                      hint: 'Enter diagnosis',
                      controller: _diagnosis,
                      validator: _required,
                    ),
                    const SizedBox(height: 16),
                    DoctorFormField(
                      label: 'Symptoms',
                      hint: 'Describe the patient’s symptoms',
                      controller: _symptoms,
                    ),
                    const SizedBox(height: 20),
                    DoctorTextArea(
                      label: 'Clinical notes & recommendations',
                      hint:
                          'Examination findings, treatment plan, and follow-up recommendations...',
                      controller: _notes,
                      minLines: 7,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledActionButton(
                      label: _saving ? 'Saving…' : 'Save medical report',
                      onTap: _saving ? null : _save,
                      backgroundColor: AppColors.dashAccent,
                      foregroundColor: Colors.white,
                    ),
                    const SizedBox(height: 12),
                    OutlinedActionButton(
                      label: 'Download PDF',
                      icon: Icons.file_download_outlined,
                      onTap: widget.onDownloadPdf,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
