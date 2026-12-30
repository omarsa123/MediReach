import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/patient_details_model.dart';
import '../../data/repositories/doctor_repository.dart';
import '../../widgets/detail_info_row.dart';
import '../../widgets/filled_action_button.dart';
import '../../widgets/load_error_view.dart';
import '../../widgets/patient_info_card.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/visit_tile.dart';
import '../cubit/load_cubit.dart';
import '../cubit/load_state.dart';
import 'doctor_routes.dart';

/// بتحمّل بيانات المريض من الباك اند بالـ id وبتعرضها
class DoctorPatientLoader extends StatelessWidget {
  const DoctorPatientLoader({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<PatientDetailsModel>(
          () => DoctorRepository().getPatient(patientId))
        ..load(),
      child: BlocBuilder<LoadCubit<PatientDetailsModel>, LoadState<PatientDetailsModel>>(
        builder: (context, state) {
          final patient = state.data;
          if (patient != null) return DoctorPatientDetailsView(patient: patient);

          return Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              child: state.status == LoadStatus.failure
                  ? LoadErrorView(
                      message: state.message,
                      onRetry: context.read<LoadCubit<PatientDetailsModel>>().load,
                    )
                  : const Center(child: CircularProgressIndicator()),
            ),
          );
        },
      ),
    );
  }
}

class DoctorPatientDetailsView extends StatelessWidget {
  const DoctorPatientDetailsView({super.key, required this.patient});

  final PatientDetailsModel patient;

  void _onViewRecords(BuildContext context) {
    // TODO: لما الباك اند يوفّر سجل المريض للدكتور
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Medical records are coming soon')));
  }

  /// الروشتة في الباك اند مربوطة بموعد، فبنستخدم آخر زيارة للمريض
  void _onWritePrescription(BuildContext context) {
    final appointmentId =
        patient.recentVisits.isEmpty ? null : patient.recentVisits.first.appointmentId;

    if (appointmentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Open an appointment with this patient to write a prescription')));
      return;
    }
    DoctorRoutes.prescription(
      context,
      patientName: patient.name,
      appointmentId: appointmentId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                children: [
                  ScreenHeader(
                    title: 'Patient details',
                    onBellTap: () => DoctorRoutes.notifications(context),
                  ),
                  const SizedBox(height: 20),
                  PatientInfoCard(
                    name: patient.name,
                    gender: patient.gender,
                    age: patient.age,
                    bloodType: patient.bloodType,
                    patientCode: patient.patientCode,
                    imagePath: patient.imagePath,
                  ),
                  const SizedBox(height: 22),
                  const SectionHeader(title: 'Personal information'),
                  const SizedBox(height: 18),
                  DetailInfoRow(icon: Icons.phone_outlined, label: 'Contact', value: patient.phone),
                  const SizedBox(height: 26),
                  DetailInfoRow(icon: Icons.mail_outline, label: 'Email', value: patient.email),
                  const SizedBox(height: 26),
                  DetailInfoRow(
                      icon: Icons.calendar_today_outlined,
                      label: 'Date of birth',
                      value: patient.dateOfBirth),
                  const SizedBox(height: 22),
                  const Divider(height: 1, color: AppColors.dashNavBorder),
                  const SizedBox(height: 22),
                  const SectionHeader(title: 'Medical history'),
                  const SizedBox(height: 12),
                  if (patient.medicalHistory.isEmpty)
                    const Text('No medical history recorded',
                        style: TextStyle(fontSize: 13, color: AppColors.dashMuted))
                  else
                    for (final item in patient.medicalHistory)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(item,
                            style: const TextStyle(fontSize: 13, color: AppColors.dashMuted)),
                      ),
                  const SizedBox(height: 12),
                  const SectionHeader(title: 'Recent visits'),
                  const SizedBox(height: 12),
                  if (patient.recentVisits.isEmpty)
                    const Text('No previous visits',
                        style: TextStyle(fontSize: 13, color: AppColors.dashMuted))
                  else
                    for (final v in patient.recentVisits)
                      VisitTile(
                        visit: v,
                        onTap: v.appointmentId == null ? null : () {},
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
                    label: 'View medical records',
                    onTap: () => _onViewRecords(context),
                    backgroundColor: AppColors.dashActionBg,
                    foregroundColor: AppColors.dashValue,
                  ),
                  const SizedBox(height: 12),
                  FilledActionButton(
                    label: 'Write prescription',
                    onTap: () => _onWritePrescription(context),
                    backgroundColor: AppColors.dashAccent,
                    foregroundColor: Colors.white,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}