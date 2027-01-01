import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/doctor/presentation/view/doctor_routes.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/appointment_status.dart';
import '../../data/models/appointment_extras.dart';
import '../../data/models/api_dates.dart';
import '../../data/models/doctor_appointment.dart';
import '../../data/repositories/doctor_repository.dart';
import '../../widgets/detail_info_row.dart';
import '../../widgets/filled_action_button.dart';
import '../../widgets/outlined_action_button.dart';
import '../../widgets/patient_info_card.dart';
import '../../widgets/status_chip.dart';
import '../cubit/doctor_cubit.dart';
import '../cubit/doctor_state.dart';
import '../cubit/load_cubit.dart';
import '../cubit/load_state.dart';

/// بتاخد الـ id بس وبتقرا الموعد من الـ Cubit، عشان الحالة تتحدث قدامك
/// لما تدوسي Accept / Decline / Start من غير ما نعيد فتح الشاشة.
class DoctorAppointmentDetailsView extends StatelessWidget {
  const DoctorAppointmentDetailsView({super.key, required this.appointmentId});

  final String appointmentId;

  /// بيغير حالة الموعد. بيرجّع true لو نجح، وبيعرض الخطأ في SnackBar لو فشل.
  Future<bool> _change(
    BuildContext context,
    AppointmentStatus next, {
    bool popAfter = false,
  }) async {
    final error = await context
        .read<DoctorCubit>()
        .updateAppointmentStatus(appointmentId, next);
    if (!context.mounted) return false;

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return false;
    }
    if (popAfter) Navigator.maybePop(context);
    return true;
  }

  Future<void> _confirmDecline(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decline this appointment?'),
        content:
            const Text('The patient will be notified that it was cancelled.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Decline',
                style: TextStyle(color: AppColors.dashDanger)),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await _change(context, AppointmentStatus.cancelled, popAfter: true);
    }
  }

  /// بيحوّل الموعد لـ InProgress، ولو نجح بيفتح مكالمة الفيديو.
  /// لما الدكتور ينهي المكالمة الموعد بيتحول لـ Completed.
  Future<void> _startConsultation(
    BuildContext context,
    DoctorAppointment appointment,
  ) async {
    final started = await _change(context, AppointmentStatus.inProgress);
    if (!started || !context.mounted) return;

    DoctorRoutes.videoConsultation(
      context,
      patientName: appointment.patientName,
      onEnd: () {
        if (context.mounted) {
          _change(context, AppointmentStatus.completed);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // بيجيب بيانات المريض الزيادة (عمر / إيميل / حساسية...) من GET providers/appointments/:id
    return BlocProvider<LoadCubit<AppointmentExtras>>(
      create: (_) => LoadCubit<AppointmentExtras>(
          () => DoctorRepository().getAppointmentExtras(appointmentId))
        ..load(),
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: BlocBuilder<DoctorCubit, DoctorState>(
          builder: (context, state) {
            final a = state.appointmentById(appointmentId);
            if (a == null) {
              return const Center(child: Text('Appointment not found'));
            }
            final busy = state.updatingId == a.id;
            final extras = context
                .select<LoadCubit<AppointmentExtras>, AppointmentExtras?>(
                    (c) => c.state.data);

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                const _Header(),
                const SizedBox(height: 20),
                PatientInfoCard(
                  name: a.patientName,
                  gender: a.patientGender,
                  age: extras?.age,
                  bloodType: a.patientBloodType,
                  patientCode: a.patientCode,
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: StatusChip(status: a.status),
                ),
                const SizedBox(height: 22),
                DetailInfoRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Appointment date',
                  value: a.dateLabel,
                ),
                const SizedBox(height: 26),
                DetailInfoRow(
                  icon: Icons.access_time,
                  label: 'Time',
                  value: a.timeLabel,
                ),
                const SizedBox(height: 26),
                DetailInfoRow(
                  icon: a.isOnline
                      ? Icons.videocam_outlined
                      : a.isHomeVisit
                          ? Icons.home_outlined
                          : Icons.apartment_outlined,
                  label: 'Type',
                  value: a.typeLabel,
                ),
                if (a.visitAddress != null) ...[
                  const SizedBox(height: 26),
                  DetailInfoRow(
                    icon: Icons.location_on_outlined,
                    label: 'Visit address',
                    value: a.visitAddress!,
                  ),
                ],
                if (extras?.email != null) ...[
                  const SizedBox(height: 26),
                  DetailInfoRow(
                    icon: Icons.mail_outline,
                    label: 'Patient email',
                    value: extras!.email!,
                  ),
                ],
                if (extras?.birthDate != null) ...[
                  const SizedBox(height: 26),
                  DetailInfoRow(
                    icon: Icons.cake_outlined,
                    label: 'Date of birth',
                    value: formatDay(extras!.birthDate!),
                  ),
                ],
                if (a.patientPhone != null) ...[
                  const SizedBox(height: 26),
                  DetailInfoRow(
                    icon: Icons.phone_outlined,
                    label: 'Patient phone',
                    value: a.patientPhone!,
                  ),
                ],
                const SizedBox(height: 26),
                _Actions(
                  appointment: a,
                  busy: busy,
                  onAccept: () => _change(context, AppointmentStatus.confirmed),
                  onDecline: () => _confirmDecline(context),
                  onStart: () => _startConsultation(context, a),
                  onComplete: () =>
                      _change(context, AppointmentStatus.completed),
                ),

                // شات / روشتة / تقرير (مخفيين لو الموعد اتلغى)
                if (a.status != AppointmentStatus.cancelled) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedActionButton(
                          label: 'Chat',
                          icon: Icons.chat_bubble_outline,
                          onTap: () =>
                              DoctorRoutes.chat(context, name: a.patientName, appointmentId: a.id),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedActionButton(
                          label: 'Prescription',
                          icon: Icons.medication_outlined,
                          onTap: () => DoctorRoutes.prescription(
                            context,
                            patientName: a.patientName,
                            appointmentId: a.id,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedActionButton(
                    label: 'Medical report',
                    icon: Icons.description_outlined,
                    onTap: () => DoctorRoutes.medicalReport(
                      context,
                      patientName: a.patientName,
                      appointmentId: a.id,
                      patientId: a.patientId,
                    ),
                  ),
                ],

                const SizedBox(height: 20),
                const Divider(height: 1, color: AppColors.dashNavBorder),
                const SizedBox(height: 20),
                _InfoSection(
                  title: 'Reason for visit',
                  body: a.visitNotes ?? 'No reason provided',
                ),
                if (extras?.medicalHistory != null) ...[
                  const SizedBox(height: 20),
                  _InfoSection(title: 'Medical history', body: extras!.medicalHistory!),
                ],
                if (extras?.allergies != null) ...[
                  const SizedBox(height: 20),
                  _InfoSection(title: 'Allergies', body: extras!.allergies!),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.appointment,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
    required this.onStart,
    required this.onComplete,
  });

  final DoctorAppointment appointment;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onStart;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    switch (appointment.status) {
      case AppointmentStatus.pending:
        return Row(
          children: [
            Expanded(
              child: FilledActionButton(
                label: busy ? 'Please wait…' : 'Accept',
                onTap: busy ? null : onAccept,
                backgroundColor: AppColors.dashAccent,
                foregroundColor: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledActionButton(
                label: 'Decline',
                onTap: busy ? null : onDecline,
                backgroundColor: AppColors.dashDangerBg,
                foregroundColor: AppColors.dashDanger,
              ),
            ),
          ],
        );

      case AppointmentStatus.confirmed:
        final canStart = appointment.canStartNow && !busy;
        return Column(
          children: [
            FilledActionButton(
              label: busy ? 'Please wait…' : 'Start consultation',
              icon: Icons.videocam_outlined,
              onTap: canStart ? onStart : null,
              backgroundColor:
                  canStart ? AppColors.dashAccent : AppColors.dashStatBg,
              foregroundColor: canStart ? Colors.white : AppColors.dashMuted,
            ),
            if (!appointment.canStartNow) ...[
              const SizedBox(height: 8),
              const Text(
                'Available 5 minutes before the appointment time',
                style: TextStyle(fontSize: 11, color: AppColors.dashText),
              ),
            ],
          ],
        );

      case AppointmentStatus.inProgress:
        return FilledActionButton(
          label: busy ? 'Please wait…' : 'Complete consultation',
          icon: Icons.check_circle_outline,
          onTap: busy ? null : onComplete,
          backgroundColor: AppColors.dashActionBg,
          foregroundColor: AppColors.dashValue,
        );

      case AppointmentStatus.completed:
      case AppointmentStatus.cancelled:
        return const SizedBox.shrink();
    }
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.dashTitle,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          body,
          style: const TextStyle(
              fontSize: 13, height: 1.5, color: AppColors.dashMuted),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.maybePop(context),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          icon: const Icon(Icons.arrow_back,
              size: 24, color: AppColors.dashAccent),
        ),
        const SizedBox(width: 14),
        const Text(
          'Appointment details',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.dashTitle,
          ),
        ),
        const Spacer(),
        IconButton(
          onPressed: () => DoctorRoutes.notifications(context),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          icon: const Icon(Icons.notifications_none,
              size: 26, color: AppColors.dashAccent),
        ),
      ],
    );
  }
}