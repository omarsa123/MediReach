import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';
import 'package:medireach/feature/patient/view_model/patient_cubit.dart';
import 'package:medireach/feature/chat/presentation/view/chat_view.dart';

import '../theme/patient_ui_theme.dart';
import '../widgets/patient_snack_bar.dart';

class AppointmentTrackingView extends StatefulWidget {
  const AppointmentTrackingView({super.key, required this.appointment});

  final PatientAppointment appointment;

  @override
  State<AppointmentTrackingView> createState() => _AppointmentTrackingViewState();
}

class _AppointmentTrackingViewState extends State<AppointmentTrackingView> {
  late String _status;
  bool _refreshing = false;
  bool _cancelling = false;

  PatientAppointment get appointment => widget.appointment;

  @override
  void initState() {
    super.initState();
    _status = appointment.status;
  }

  String get _normalizedStatus => _status
      .toLowerCase()
      .replaceAll('_', '')
      .replaceAll(' ', '')
      .replaceAll('-', '');

  bool get _isCancelled => _normalizedStatus == 'cancelled' || _normalizedStatus == 'canceled';
  bool get _isCompleted => _normalizedStatus == 'completed';
  bool get _canCancel => ['pending', 'confirmed', 'accepted'].contains(_normalizedStatus);

  bool get _isHomeVisit {
    final mode = appointment.provider.deliveryModeFor(appointment.service).toLowerCase();
    return mode.contains('home');
  }

  String get _currentStepLabel {
    switch (_normalizedStatus) {
      case 'confirmed':
      case 'accepted':
        return 'Accepted';
      case 'inprogress':
        return _isHomeVisit ? 'On the way' : 'In progress';
      case 'completed':
        return 'Completed';
      case 'cancelled':
      case 'canceled':
        return 'Cancelled';
      default:
        return 'Pending';
    }
  }

  Future<void> _refreshStatus() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      final appointments = await context.read<PatientCubit>().getAppointments();
      final latest = appointments.where((item) => item.id == appointment.id);
      if (latest.isNotEmpty && mounted) {
        setState(() => _status = latest.first.status);
      }
    } catch (_) {
      if (mounted) {
        PatientSnackBar.show(
          context,
          message: 'Could not refresh request status. Please try again.',
          type: PatientSnackBarType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _cancelRequest() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel request?'),
        content: const Text('Are you sure you want to cancel this request?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep request'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await context.read<PatientCubit>().cancelAppointment(appointment.id);
      if (!mounted) return;
      setState(() {
        _status = 'Cancelled';
        _cancelling = false;
      });
      PatientSnackBar.show(
        context,
        message: 'Your request has been cancelled.',
        type: PatientSnackBarType.success,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _cancelling = false);
      PatientSnackBar.show(
        context,
        message: 'Could not cancel this request. Please try again.',
        type: PatientSnackBarType.error,
      );
    }
  }

  Future<void> _callProvider() async {
    var phone = appointment.provider.phone.trim();

    // Appointment responses may omit the provider phone even though the
    // provider details endpoint exposes it. Fetch it on demand before giving up.
    if (phone.isEmpty && appointment.provider.id.trim().isNotEmpty) {
      try {
        final provider = await context
            .read<PatientCubit>()
            .getProviderDetails(appointment.provider.id);
        phone = provider.phone.trim();
      } catch (_) {
        // Show the same clear fallback below if the details request fails.
      }
    }

    if (!mounted) return;
    if (phone.isEmpty) {
      PatientSnackBar.show(
        context,
        message: 'The provider phone number is not available yet.',
        type: PatientSnackBarType.info,
      );
      return;
    }

    // Keep the international + prefix and digits; remove visual separators.
    final dialablePhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (dialablePhone.replaceAll('+', '').length < 5) {
      PatientSnackBar.show(
        context,
        message: 'The provider phone number is invalid.',
        type: PatientSnackBarType.error,
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: dialablePhone);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        PatientSnackBar.show(
          context,
          message: 'No phone app is available on this device.',
          type: PatientSnackBarType.error,
        );
      }
    } catch (_) {
      if (!mounted) return;
      PatientSnackBar.show(
        context,
        message: 'Could not open the phone app.',
        type: PatientSnackBarType.error,
      );
    }
  }

  void _openChat() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatView(
          name: appointment.provider.name,
          subtitle: appointment.provider.specialty,
          imagePath: appointment.provider.profilePictureUrl,
          appointmentId: appointment.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mode = appointment.provider.deliveryModeFor(appointment.service).toLowerCase();
    final isHome = mode.contains('home');
    final dateLabel =
        '${appointment.date.day} ${_month(appointment.date.month)} ${appointment.date.year}';
    return Scaffold(
      backgroundColor: PatientUiTheme.background,
      appBar: AppBar(
        title: const Text('Request Status',
            style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Refresh status',
            onPressed: _refreshing ? null : _refreshStatus,
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshStatus,
        color: PatientUiTheme.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _requestSummary(dateLabel: dateLabel, isHome: isHome),
            const SizedBox(height: 12),
            _timeline(),
            const SizedBox(height: 12),
            _providerCard(),
            if (_canCancel) ...[
              const SizedBox(height: 18),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: _cancelling ? null : _cancelRequest,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade200),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13)),
                  ),
                  child: Text(_cancelling ? 'Cancelling...' : 'Cancel request'),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Center(
              child: TextButton.icon(
                onPressed: _refreshing ? null : _refreshStatus,
                icon: const Icon(Icons.sync_rounded, size: 17),
                label: const Text('Refresh request status'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _requestSummary({required String dateLabel, required bool isHome}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  appointment.service.title,
                  style: const TextStyle(
                    color: PatientUiTheme.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _statusPill(_currentStepLabel),
            ],
          ),
          const SizedBox(height: 8),
          _detailLine(Icons.calendar_today_outlined, '$dateLabel · ${appointment.time}'),
          if (isHome && appointment.address.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            _detailLine(Icons.location_on_outlined, appointment.address),
          ] else if (appointment.provider.organizationFor(appointment.service).isNotEmpty) ...[
            const SizedBox(height: 6),
            _detailLine(Icons.local_hospital_outlined,
                appointment.provider.organizationFor(appointment.service)),
          ],
          const SizedBox(height: 6),
          _detailLine(Icons.confirmation_number_outlined, 'Request ID: ${appointment.id}'),
        ],
      ),
    );
  }

  Widget _timeline() {
    final labels = [
      ('Pending', 'Request sent'),
      ('Accepted', '${appointment.provider.name} accepted'),
      (_isHomeVisit ? 'On the way' : 'In progress', _isHomeVisit ? 'Provider is on the way' : 'Appointment is in progress'),
      ('Completed', 'Visit summary after the appointment'),
    ];
    final activeIndex = switch (_normalizedStatus) {
      'confirmed' || 'accepted' => 1,
      'inprogress' => 2,
      'completed' => 3,
      _ => 0,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 17, 16, 15),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Request progress',
              style: TextStyle(
                  color: PatientUiTheme.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 14)),
          const SizedBox(height: 15),
          if (_isCancelled)
            Row(
              children: [
                const Icon(Icons.cancel_outlined, color: Colors.red, size: 23),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('This request has been cancelled.',
                      style: TextStyle(
                          color: Colors.red, fontWeight: FontWeight.w700)),
                ),
              ],
            )
          else
            ...List.generate(labels.length, (index) {
              final done = index < activeIndex || _isCompleted;
              final current = index == activeIndex && !_isCompleted;
              final color = done || current
                  ? PatientUiTheme.primary
                  : PatientUiTheme.border;
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 25,
                      child: Column(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: done ? PatientUiTheme.primary : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: color, width: 1.5),
                            ),
                            child: done
                                ? const Icon(Icons.check_rounded,
                                    color: Colors.white, size: 15)
                                : current
                                    ? const Center(
                                        child: CircleAvatar(
                                          radius: 4,
                                          backgroundColor: PatientUiTheme.primary,
                                        ),
                                      )
                                    : null,
                          ),
                          if (index != labels.length - 1)
                            Expanded(
                              child: Container(
                                width: 2,
                                color: index < activeIndex
                                    ? PatientUiTheme.primary
                                    : PatientUiTheme.border,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 18, top: 1),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(labels[index].$1,
                                style: TextStyle(
                                  color: current || done
                                      ? PatientUiTheme.text
                                      : PatientUiTheme.muted,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                )),
                            const SizedBox(height: 3),
                            Text(
                              index == 0
                                  ? 'Request submitted'
                                  : labels[index].$2,
                              style: const TextStyle(
                                  color: PatientUiTheme.muted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _providerCard() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          CircleAvatar(
            radius: 23,
            backgroundColor: PatientUiTheme.softPrimary,
            backgroundImage: (appointment.provider.profilePictureUrl?.isNotEmpty ?? false)
                ? NetworkImage(appointment.provider.profilePictureUrl!)
                : null,
            child: (appointment.provider.profilePictureUrl?.isNotEmpty ?? false)
                ? null
                : Text(appointment.provider.initials,
                    style: const TextStyle(
                        color: PatientUiTheme.primaryDark,
                        fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(appointment.provider.name,
                    style: const TextStyle(
                        color: PatientUiTheme.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 13)),
                const SizedBox(height: 3),
                Text(appointment.provider.specialty,
                    style: const TextStyle(
                        color: PatientUiTheme.muted, fontSize: 11)),
              ],
            ),
          ),
          _roundAction(Icons.chat_bubble_outline_rounded, 'Chat', _openChat),
          const SizedBox(width: 8),
          _roundAction(Icons.call_outlined, 'Call', _callProvider),
        ],
      ),
    );
  }

  Widget _roundAction(IconData icon, String tooltip, VoidCallback action) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: PatientUiTheme.softPrimary,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: action,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, color: PatientUiTheme.primary, size: 19),
          ),
        ),
      ),
    );
  }

  Widget _detailLine(IconData icon, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: PatientUiTheme.muted),
          const SizedBox(width: 7),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    color: PatientUiTheme.muted, fontSize: 11, height: 1.35)),
          ),
        ],
      );

  Widget _statusPill(String value) {
    final cancelled = _isCancelled;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: cancelled ? const Color(0xFFFFEEEE) : PatientUiTheme.softPrimary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(value,
          style: TextStyle(
            color: cancelled ? Colors.red.shade700 : PatientUiTheme.primaryDark,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          )),
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PatientUiTheme.border),
      );

  String _month(int month) =>
      const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][month - 1];
}
