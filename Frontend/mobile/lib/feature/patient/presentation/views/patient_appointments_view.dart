import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/patient/view_model/patient_cubit.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';
import 'package:medireach/feature/patient/data/local/patient_review_store.dart';

import '../theme/patient_ui_theme.dart';
import '../widgets/patient_bottom_navigation.dart';
import '../widgets/patient_snack_bar.dart';
import 'appointment_detail_view.dart';
import 'find_providers_view.dart';
import 'patient_home_view.dart';
import 'patient_profile_view.dart';
import 'rate_doctor_view.dart';
import '../../../chat/presentation/view/chat_view.dart';
import 'patient_messages_view.dart';

class PatientAppointmentsView extends StatefulWidget {
  const PatientAppointmentsView({super.key});

  @override
  State<PatientAppointmentsView> createState() =>
      _PatientAppointmentsViewState();
}

class _PatientAppointmentsViewState extends State<PatientAppointmentsView> {
  String _filter = 'All';
  List<PatientAppointment> _appointments = [];
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadAppointments();
  }

  Future<void> _loadAppointments() async {
    setState(() { _loading = true; _loadError = null; });
    try {
      final appointments = await context.read<PatientCubit>().getAppointments();
      if (!mounted) return;
      setState(() {
        _appointments = appointments;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error.toString();
      });
    }
  }

  Future<void> _openRate(PatientAppointment appointment) async {
    if (!PatientReviewStore.canReview(appointment)) return;
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RateDoctorView(appointment: appointment),
      ),
    );
    if (submitted == true && mounted) setState(() {});
  }

  Future<void> _openDetails(PatientAppointment appointment) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AppointmentDetailView(appointment: appointment),
      ),
    );
    if (mounted && changed == true) {
      await _loadAppointments();
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _appointments
        .where((appointment) =>
            _filter == 'All' ||
            appointment.status.toLowerCase() == _filter.toLowerCase())
        .toList();

    return Scaffold(
      backgroundColor: PatientUiTheme.background,
      appBar: AppBar(
        title: const Text('My Appointments',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      bottomNavigationBar: PatientBottomNavigation(
        selectedIndex: 2,
        onDestinationSelected: (index) {
          if (index == 2) return;
          if (index == 0) {
            Navigator.pushReplacement(context,
                MaterialPageRoute(builder: (_) => const PatientHomeView()));
          } else if (index == 1) {
            Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                    builder: (_) => const Scaffold(body: FindProvidersView())));
          } else if (index == 4) {
            Navigator.pushReplacement(context,
                MaterialPageRoute(builder: (_) => const PatientProfileView()));
          } else if (index == 3) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientMessagesView()));
          }
        },
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 5, 20, 7),
              itemCount: const ['All', 'Pending', 'Confirmed', 'Completed', 'Cancelled'].length,
              separatorBuilder: (_, __) => const SizedBox(width: 9),
              itemBuilder: (context, index) {
                const filters = ['All', 'Pending', 'Confirmed', 'Completed', 'Cancelled'];
                final filter = filters[index];
                return ChoiceChip(
                  label: Text(filter, maxLines: 1,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  selected: _filter == filter,
                  onSelected: (_) => setState(() => _filter = filter),
                  selectedColor: PatientUiTheme.softPrimary,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: _filter == filter
                        ? PatientUiTheme.primary
                        : PatientUiTheme.border,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  showCheckmark: false,
                );
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _loadError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.cloud_off_outlined, size: 42, color: PatientUiTheme.muted),
                              const SizedBox(height: 10),
                              const Text('Could not load appointments', style: TextStyle(color: PatientUiTheme.text, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              Text(_loadError!, textAlign: TextAlign.center, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 11)),
                              TextButton(onPressed: _loadAppointments, child: const Text('Retry')),
                            ],
                          ),
                        ),
                      )
                    : list.isEmpty
                        ? const Center(
                            child: Text('No appointments found.',
                                style: TextStyle(color: PatientUiTheme.muted)))
                        : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 11),
                    itemBuilder: (context, index) => _AppointmentCard(
                      appointment: list[index],
                      onTap: () => _openDetails(list[index]),
                      onRate: () => _openRate(list[index]),
                      onChat: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatView(
                        name: list[index].provider.name,
                        subtitle: list[index].provider.specialty,
                        imagePath: list[index].provider.profilePictureUrl,
                        appointmentId: list[index].id,
                      ))),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.onTap,
    required this.onRate,
    required this.onChat,
  });

  final PatientAppointment appointment;
  final VoidCallback onTap;
  final VoidCallback onRate;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    final completed = appointment.status.toLowerCase() == 'completed';
    final reviewed = appointment.review != null;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: PatientUiTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(appointment.service.title,
                        style: const TextStyle(
                            color: PatientUiTheme.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ),
                  _StatusPill(status: appointment.status),
                ],
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: PatientUiTheme.softPrimary,
                    child: Text(appointment.provider.initials,
                        style: const TextStyle(
                            color: PatientUiTheme.primaryDark,
                            fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(appointment.provider.name,
                            style: const TextStyle(
                                color: PatientUiTheme.text,
                                fontWeight: FontWeight.w700)),
                        Text(appointment.provider.specialty,
                            style: const TextStyle(
                                color: PatientUiTheme.muted, fontSize: 11)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: PatientUiTheme.muted),
                ],
              ),
              const Divider(height: 22),
              Row(
                children: [
                  const Icon(Icons.calendar_today_outlined,
                      size: 14, color: PatientUiTheme.muted),
                  const SizedBox(width: 5),
                  Text(
                    '${appointment.date.day}/${appointment.date.month}/${appointment.date.year}',
                    style: const TextStyle(
                        fontSize: 11, color: PatientUiTheme.muted),
                  ),
                  const SizedBox(width: 14),
                  const Icon(Icons.access_time_rounded,
                      size: 14, color: PatientUiTheme.muted),
                  const SizedBox(width: 5),
                  Text(appointment.time,
                      style: const TextStyle(
                          fontSize: 11, color: PatientUiTheme.muted)),
                  const Spacer(),
                  Text('EGP ${appointment.price.toStringAsFixed(0)}',
                      style: const TextStyle(
                          color: PatientUiTheme.text,
                          fontWeight: FontWeight.w800,
                          fontSize: 12)),
                ],
              ),
              if (['confirmed', 'inprogress', 'completed'].contains(appointment.status.toLowerCase().replaceAll(' ', ''))) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: OutlinedButton.icon(
                    onPressed: onChat,
                    icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                    label: const Text('Message Doctor'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PatientUiTheme.primaryDark,
                      side: const BorderSide(color: PatientUiTheme.border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
              if (completed) ...[
                const SizedBox(height: 13),
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: reviewed
                      ? OutlinedButton.icon(
                          onPressed: onTap,
                          icon: const Icon(Icons.check_circle_rounded, size: 16),
                          label: Text('Reviewed · ${appointment.review!.rating}/5'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PatientUiTheme.primaryDark,
                            side: const BorderSide(color: PatientUiTheme.border),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        )
                      : FilledButton.icon(
                          onPressed: onRate,
                          icon: const Icon(Icons.star_rounded, size: 18),
                          label: const Text('Rate Doctor'),
                          style: FilledButton.styleFrom(
                            backgroundColor: PatientUiTheme.primary,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final completed = status.toLowerCase() == 'completed';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: completed ? PatientUiTheme.softPrimary : const Color(0xFFF1F5F5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status,
          style: TextStyle(
              color: completed
                  ? PatientUiTheme.primaryDark
                  : PatientUiTheme.muted,
              fontSize: 10,
              fontWeight: FontWeight.w700)),
    );
  }
}
