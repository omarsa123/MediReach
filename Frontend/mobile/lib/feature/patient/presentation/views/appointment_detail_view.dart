import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/patient/view_model/patient_cubit.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';
import 'package:medireach/feature/patient/data/local/patient_review_store.dart';

import '../theme/patient_ui_theme.dart';
import '../widgets/patient_snack_bar.dart';
import 'patient_appointments_view.dart';
import 'rate_doctor_view.dart';
import 'appointment_tracking_view.dart';
import 'patient_video_consultation_view.dart';

class AppointmentDetailView extends StatefulWidget {
  const AppointmentDetailView({super.key, required this.appointment});
  final PatientAppointment appointment;

  @override
  State<AppointmentDetailView> createState() => _AppointmentDetailViewState();
}

class _AppointmentDetailViewState extends State<AppointmentDetailView> {
  PatientAppointment get appointment => widget.appointment;
  bool _cancelling = false;

  String get _mode => appointment.provider
      .deliveryModeFor(appointment.service)
      .toLowerCase()
      .replaceAll(RegExp(r'[_\-\s]+'), '');

  bool get _isHome => _mode.contains('home');
  bool get _isOnline => _mode.contains('online');
  bool get _isInPerson => !_isHome && !_isOnline;
  bool get _isCompleted => appointment.status.toLowerCase() == 'completed';
  bool get _isActive => ['pending', 'confirmed', 'accepted', 'inprogress', 'in progress']
      .contains(appointment.status.toLowerCase());
  bool get _canCancel => ['pending', 'confirmed', 'accepted']
      .contains(appointment.status.toLowerCase());

  Future<void> _cancelAppointment() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel appointment?'),
        content: const Text('Are you sure you want to cancel this appointment?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Keep appointment')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Cancel appointment')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await context.read<PatientCubit>().cancelAppointment(appointment.id);
      if (!mounted) return;
      PatientSnackBar.show(context, message: 'Your appointment has been cancelled.', type: PatientSnackBarType.success);
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _cancelling = false);
      PatientSnackBar.show(context, message: 'We couldn’t cancel this appointment. Please try again.', type: PatientSnackBarType.error);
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

  String get _formattedDate {
    const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${weekdays[appointment.date.weekday - 1]}, ${appointment.date.day} ${months[appointment.date.month - 1]} ${appointment.date.year}';
  }

  String get _statusLabel {
    final value = appointment.status.toLowerCase();
    if (value == 'completed') return 'Completed';
    if (value == 'cancelled' || value == 'canceled') return 'Cancelled';
    if (value == 'inprogress' || value == 'in progress') return 'In progress';
    if (value == 'pending') return 'Pending';
    return 'Confirmed';
  }

  @override
  Widget build(BuildContext context) {
    final reviewed = appointment.review != null;
    final organization = appointment.provider.organizationFor(appointment.service).trim();
    return Scaffold(
      backgroundColor: PatientUiTheme.background,
      appBar: AppBar(
        title: const Text('Appointment Details', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'My appointments',
            onPressed: () => Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const PatientAppointmentsView()),
              (route) => false,
            ),
            icon: const Icon(Icons.calendar_month_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _statusHeader(),
          const SizedBox(height: 14),
          _appointmentCard(),
          const SizedBox(height: 12),
          _providerCard(),
          if (_isInPerson && organization.isNotEmpty) ...[
            const SizedBox(height: 12),
            _locationCard(
              title: 'Clinic',
              subtitle: organization,
              icon: Icons.location_on_outlined,
              footnote: 'Your appointment will take place at this location.',
            ),
          ] else if (_isHome && appointment.address.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            _locationCard(
              title: 'Visit address',
              subtitle: appointment.address,
              icon: Icons.home_work_outlined,
              footnote: 'Please make sure the address is correct before the visit.',
            ),
          ] else if (_isOnline) ...[
            const SizedBox(height: 12),
            _locationCard(
              title: 'Online consultation',
              subtitle: 'Video consultation',
              icon: Icons.videocam_outlined,
              footnote: 'Your consultation details will be available before the appointment.',
            ),
          ],
          if (appointment.visitNotes.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            _locationCard(
              title: 'Visit notes',
              subtitle: appointment.visitNotes,
              icon: Icons.notes_rounded,
            ),
          ],
          if (reviewed) ...[
            const SizedBox(height: 12),
            _reviewSummary(appointment.review!),
          ] else if (_isCompleted) ...[
            const SizedBox(height: 12),
            _ratePrompt(),
          ],
          if (_canCancel) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 46,
              child: OutlinedButton.icon(
                onPressed: _cancelling ? null : _cancelAppointment,
                icon: const Icon(Icons.close_rounded, size: 18),
                label: Text(_cancelling ? 'Cancelling...' : 'Cancel appointment'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade200),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
              ),
            ),
          ],
          if (_isActive) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AppointmentTrackingView(appointment: appointment)),
                ),
                icon: const Icon(Icons.route_rounded, size: 19),
                label: const Text('Track Appointment', style: TextStyle(fontWeight: FontWeight.w700)),
                style: FilledButton.styleFrom(
                  backgroundColor: PatientUiTheme.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
              ),
            ),
          ],
          if (_isOnline &&
              ['confirmed', 'inprogress', 'in progress']
                  .contains(appointment.status.toLowerCase())) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PatientVideoConsultationView(
                      appointmentId: appointment.id,
                      providerName: appointment.provider.name,
                    ),
                  ),
                ),
                icon: const Icon(Icons.video_call_rounded, size: 21),
                label: const Text(
                  'Join Video Consultation',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: PatientUiTheme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const PatientAppointmentsView()),
                (route) => false,
              ),
              icon: const Icon(Icons.calendar_month_rounded, size: 18),
              label: const Text('Back to Appointments'),
              style: OutlinedButton.styleFrom(
                foregroundColor: PatientUiTheme.primaryDark,
                side: BorderSide(color: PatientUiTheme.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusHeader() {
    final isCancelled = _statusLabel == 'Cancelled';
    final color = isCancelled ? Colors.red.shade700 : PatientUiTheme.primary;
    final background = isCancelled ? const Color(0xFFFFF0F0) : PatientUiTheme.softPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PatientUiTheme.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(13)),
            child: Icon(
              _isCompleted ? Icons.check_circle_outline_rounded : Icons.event_note_rounded,
              color: color,
              size: 23,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Booking status', style: TextStyle(color: PatientUiTheme.muted, fontSize: 11)),
                const SizedBox(height: 3),
                Text(_statusLabel, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 15)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(color: PatientUiTheme.background, borderRadius: BorderRadius.circular(8)),
            child: Text('#${appointment.id}', style: const TextStyle(color: PatientUiTheme.muted, fontSize: 10, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _appointmentCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Appointment', style: TextStyle(color: PatientUiTheme.text, fontSize: 15, fontWeight: FontWeight.w800))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(color: PatientUiTheme.softPrimary, borderRadius: BorderRadius.circular(20)),
                child: Text(_isHome ? 'Home Visit' : _isOnline ? 'Online' : 'In-Person', style: const TextStyle(color: PatientUiTheme.primaryDark, fontSize: 10, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(appointment.service.title, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 12)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _appointmentFact(Icons.calendar_today_outlined, 'DATE', _formattedDate)),
              const SizedBox(width: 10),
              Expanded(child: _appointmentFact(Icons.access_time_rounded, 'TIME', appointment.time)),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: PatientUiTheme.border),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.receipt_long_outlined, color: PatientUiTheme.muted, size: 18),
              const SizedBox(width: 8),
              const Expanded(child: Text('Appointment fee', style: TextStyle(color: PatientUiTheme.muted, fontSize: 12))),
              Text('EGP ${appointment.price.toStringAsFixed(2)}', style: const TextStyle(color: PatientUiTheme.primaryDark, fontSize: 15, fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _appointmentFact(IconData icon, String label, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: PatientUiTheme.background, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: PatientUiTheme.primary, size: 17),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: .5)),
                const SizedBox(height: 4),
                Text(value, style: const TextStyle(color: PatientUiTheme.text, fontSize: 11, fontWeight: FontWeight.w700, height: 1.3)),
              ],
            ),
          ),
        ],
      );

  Widget _providerCard() => Container(
        padding: const EdgeInsets.all(15),
        decoration: _cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Your provider', style: TextStyle(color: PatientUiTheme.text, fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 13),
            Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: PatientUiTheme.softPrimary,
                  backgroundImage: (appointment.provider.profilePictureUrl?.isNotEmpty ?? false)
                      ? NetworkImage(appointment.provider.profilePictureUrl!)
                      : null,
                  child: (appointment.provider.profilePictureUrl?.isNotEmpty ?? false)
                      ? null
                      : Text(appointment.provider.initials, style: const TextStyle(color: PatientUiTheme.primaryDark, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(appointment.provider.name, style: const TextStyle(color: PatientUiTheme.text, fontSize: 13, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(appointment.provider.specialty, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 11)),
                    ],
                  ),
                ),
                if (appointment.provider.isVerified)
                  const Icon(Icons.verified_rounded, color: PatientUiTheme.primary, size: 19),
              ],
            ),
          ],
        ),
      );

  Widget _locationCard({required String title, required String subtitle, required IconData icon, String? footnote}) => Container(
        padding: const EdgeInsets.all(15),
        decoration: _cardDecoration(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: PatientUiTheme.softPrimary, borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, color: PatientUiTheme.primary, size: 19),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: PatientUiTheme.text, fontSize: 13, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 12, height: 1.4)),
                  if (footnote != null) ...[
                    const SizedBox(height: 5),
                    Text(footnote, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 10, height: 1.35)),
                  ],
                ],
              ),
            ),
          ],
        ),
      );

  Widget _ratePrompt() => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(color: PatientUiTheme.softPrimary, borderRadius: BorderRadius.circular(15)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [Icon(Icons.star_outline_rounded, color: PatientUiTheme.primaryDark), SizedBox(width: 8), Expanded(child: Text('How was your appointment?', style: TextStyle(color: PatientUiTheme.primaryDark, fontWeight: FontWeight.w800, fontSize: 13)))]),
            const SizedBox(height: 6),
            const Text('Share your experience with the provider.', style: TextStyle(color: PatientUiTheme.primaryDark, fontSize: 11)),
            const SizedBox(height: 11),
            SizedBox(width: double.infinity, height: 42, child: FilledButton.icon(onPressed: _rate, icon: const Icon(Icons.star_rounded, size: 17), label: const Text('Rate provider'), style: FilledButton.styleFrom(backgroundColor: PatientUiTheme.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))))),
          ],
        ),
      );

  Widget _reviewSummary(PatientReview review) => Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Your review', style: TextStyle(color: PatientUiTheme.text, fontWeight: FontWeight.w800)),
            const SizedBox(height: 9),
            Row(
              children: [
                ...List.generate(5, (index) => Icon(index < review.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 18, color: PatientUiTheme.warning)),
                const SizedBox(width: 8),
                Text('${review.rating}/5', style: const TextStyle(color: PatientUiTheme.text, fontWeight: FontWeight.w800)),
                const Spacer(),
                const Icon(Icons.check_circle_rounded, color: PatientUiTheme.primary, size: 16),
                const SizedBox(width: 4),
                const Text('Reviewed', style: TextStyle(color: PatientUiTheme.primary, fontSize: 10, fontWeight: FontWeight.w700)),
              ],
            ),
            if (review.tags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: review.tags.map((tag) => Chip(label: Text(tag, style: const TextStyle(fontSize: 10)), visualDensity: VisualDensity.compact, backgroundColor: PatientUiTheme.softPrimary, side: BorderSide.none)).toList()),
            ],
            if (review.comment.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(review.comment, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 12, height: 1.5)),
            ],
          ],
        ),
      );

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PatientUiTheme.border),
      );
}
