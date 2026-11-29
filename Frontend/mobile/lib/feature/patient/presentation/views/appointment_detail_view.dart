import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/patient/view_model/patient_cubit.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';
import 'package:medireach/feature/patient/data/local/patient_review_store.dart';

import '../theme/patient_ui_theme.dart';
import '../widgets/patient_snack_bar.dart';
import 'patient_appointments_view.dart';
import 'rate_doctor_view.dart';

class AppointmentDetailView extends StatefulWidget {
  const AppointmentDetailView({super.key, required this.appointment});
  final PatientAppointment appointment;

  @override
  State<AppointmentDetailView> createState() => _AppointmentDetailViewState();
}

class _AppointmentDetailViewState extends State<AppointmentDetailView> {
  PatientAppointment get appointment => widget.appointment;
  bool _cancelling = false;

  Future<void> _cancelAppointment() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel appointment?'),
        content: const Text('Are you sure you want to cancel this appointment?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep appointment')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel appointment')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await context.read<PatientCubit>().cancelAppointment(appointment.id);
      if (!mounted) return;
      PatientSnackBar.show(
        context,
        message: 'Your appointment has been cancelled.',
        type: PatientSnackBarType.success,
      );
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _cancelling = false);
      PatientSnackBar.show(
        context,
        message: 'We couldn’t cancel this appointment. Please try again.',
        type: PatientSnackBarType.error,
      );
    }
  }

  Future<void> _rate() async {
    if (!PatientReviewStore.canReview(appointment)) return;
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => RateDoctorView(appointment: appointment)),
    );
    if (submitted == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final reviewed = appointment.review != null;
    final completed = appointment.status.toLowerCase() == 'completed';
    return Scaffold(
      backgroundColor: PatientUiTheme.background,
      appBar: AppBar(
          title: const Text('Appointment Details',
              style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: PatientUiTheme.border)),
            child: Column(
              children: [
                Icon(
                  completed ? Icons.task_alt_rounded : Icons.event_available_rounded,
                  color: PatientUiTheme.primary,
                  size: 42,
                ),
                const SizedBox(height: 10),
                Text(appointment.status,
                    style: const TextStyle(
                        color: PatientUiTheme.primary,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(appointment.id,
                    style: const TextStyle(
                        color: PatientUiTheme.muted, fontSize: 11)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _section('Provider', [
            appointment.provider.name,
            appointment.provider.specialty,
            appointment.provider.organization,
          ]),
          _section('Appointment', [
            appointment.service.title,
            '${appointment.date.day}/${appointment.date.month}/${appointment.date.year}',
            appointment.time,
            'EGP ${appointment.price.toStringAsFixed(0)}',
          ]),
          if (appointment.service.id == 'clinic_appointment')
            _section('Clinic Location', [appointment.provider.organization]),
          if (appointment.service.id == 'home_visit' &&
              appointment.address.isNotEmpty)
            _section('Home Visit Address', [appointment.address]),
          if (appointment.service.id == 'online_consultation')
            _section('Online Consultation', [
              'Video consultation with your healthcare provider at the scheduled time.',
            ]),
          if (reviewed) ...[
            _reviewSummary(appointment.review!),
          ] else if (completed) ...[
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: PatientUiTheme.softPrimary,
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Row(
                children: [
                  Icon(Icons.star_outline_rounded,
                      color: PatientUiTheme.primaryDark),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Your appointment is complete. Share your experience with the provider.',
                      style: TextStyle(
                          color: PatientUiTheme.primaryDark,
                          fontSize: 11,
                          height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 49,
              child: FilledButton.icon(
                onPressed: _rate,
                icon: const Icon(Icons.star_rounded),
                label: const Text('Rate Doctor'),
                style: FilledButton.styleFrom(
                  backgroundColor: PatientUiTheme.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13)),
                ),
              ),
            ),
          ],
          if (['pending', 'confirmed'].contains(appointment.status.toLowerCase())) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 47,
              child: OutlinedButton.icon(
                onPressed: _cancelling ? null : _cancelAppointment,
                icon: const Icon(Icons.cancel_outlined),
                label: Text(_cancelling ? 'Cancelling...' : 'Cancel Appointment'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade200),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                  builder: (_) => const PatientAppointmentsView()),
              (route) => false,
            ),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Return to Appointments'),
          ),
        ],
      ),
    );
  }

  Widget _reviewSummary(PatientReview review) => Container(
        margin: const EdgeInsets.only(top: 5),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: PatientUiTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Your review',
                style: TextStyle(
                    color: PatientUiTheme.text,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 9),
            Row(
              children: [
                ...List.generate(
                  5,
                  (index) => Icon(
                    index < review.rating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 18,
                    color: PatientUiTheme.warning,
                  ),
                ),
                const SizedBox(width: 8),
                Text('${review.rating}/5',
                    style: const TextStyle(
                        color: PatientUiTheme.text,
                        fontWeight: FontWeight.w800)),
                const Spacer(),
                const Icon(Icons.check_circle_rounded,
                    color: PatientUiTheme.primary, size: 16),
                const SizedBox(width: 4),
                const Text('Reviewed',
                    style: TextStyle(
                        color: PatientUiTheme.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
              ],
            ),
            if (review.tags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: review.tags
                    .map((tag) => Chip(
                          label: Text(tag, style: const TextStyle(fontSize: 10)),
                          visualDensity: VisualDensity.compact,
                          backgroundColor: PatientUiTheme.softPrimary,
                          side: BorderSide.none,
                        ))
                    .toList(),
              ),
            ],
            if (review.comment.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(review.comment,
                  style: const TextStyle(
                      color: PatientUiTheme.muted,
                      fontSize: 12,
                      height: 1.5)),
            ],
          ],
        ),
      );

  Widget _section(String title, List<String> lines) => Container(
        margin: const EdgeInsets.only(bottom: 13),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: PatientUiTheme.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: PatientUiTheme.text, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            ...lines.map((value) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(value,
                      style: const TextStyle(
                          color: PatientUiTheme.muted, fontSize: 13)),
                )),
          ],
        ),
      );
}
