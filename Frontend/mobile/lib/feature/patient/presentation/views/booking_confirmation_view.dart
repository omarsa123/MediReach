import 'package:flutter/material.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';

import '../theme/patient_ui_theme.dart';
import 'appointment_tracking_view.dart';

class BookingConfirmationView extends StatelessWidget {
  const BookingConfirmationView({super.key, required this.appointment});
  final PatientAppointment appointment;
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: PatientUiTheme.background,
    appBar: AppBar(automaticallyImplyLeading: false, title: const Text('Booking Confirmation', style: TextStyle(fontWeight: FontWeight.w700))),
    body: Padding(padding: const EdgeInsets.all(22), child: Column(children: [
      const Spacer(),
      Container(width: 94, height: 94, decoration: const BoxDecoration(color: PatientUiTheme.softPrimary, shape: BoxShape.circle), child: const Icon(Icons.check_rounded, color: PatientUiTheme.primary, size: 54)),
      const SizedBox(height: 22),
      const Text('Booking Request Submitted', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: PatientUiTheme.text)),
      const SizedBox(height: 8),
      Text('Your booking request has been sent. The current status is ${appointment.status}.', textAlign: TextAlign.center, style: TextStyle(color: PatientUiTheme.muted, height: 1.5)),
      const SizedBox(height: 24),
      Container(width: double.infinity, padding: const EdgeInsets.all(17), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: PatientUiTheme.border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _row('Booking ID', appointment.id),
        _row('Provider', appointment.provider.name),
        _row('Appointment Type', appointment.service.title),
        if (appointment.provider.organizationFor(appointment.service).isNotEmpty)
          _row('Organization', appointment.provider.organizationFor(appointment.service)),
        _row('Date', '${appointment.date.day}/${appointment.date.month}/${appointment.date.year}'),
        _row('Time', appointment.time),
        if (appointment.provider.deliveryModeFor(appointment.service).toLowerCase().contains('home') && appointment.address.isNotEmpty)
          _row('Visit Address', appointment.address),
        if (appointment.provider.deliveryModeFor(appointment.service).toLowerCase().contains('online'))
          _row('Consultation', 'Video call'),
        _row('Total', 'EGP ${appointment.price.toStringAsFixed(2)}'),
      ])),
      const Spacer(),
      SizedBox(width: double.infinity, height: 51, child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: PatientUiTheme.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
        onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => AppointmentTrackingView(appointment: appointment))),
        child: const Text('Track Request', style: TextStyle(fontWeight: FontWeight.w700)),
      )),
      const SizedBox(height: 10),
      TextButton(onPressed: () => Navigator.popUntil(context, (route) => route.isFirst), child: const Text('Back to Home')),
    ])),
  );
  Widget _row(String label, String value) => Padding(padding: const EdgeInsets.only(bottom: 11), child: Row(children: [SizedBox(width: 88, child: Text(label, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 11))), Expanded(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(color: PatientUiTheme.text, fontWeight: FontWeight.w600, fontSize: 12)))]));
}
