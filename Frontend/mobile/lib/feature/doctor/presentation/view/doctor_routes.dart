import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/chat/presentation/view/chat_view.dart';

import '../../data/models/doctor_profile.dart';
import '../cubit/doctor_cubit.dart';
import '../cubit/doctor_settings_cubit.dart';
import 'doctor_notifications_view.dart';
import 'doctor_payments_view.dart';
import 'doctor_video_consultation_view.dart';
import 'edit_doctor_profile_view.dart';
import 'manage_availability_view.dart';
import 'medical_report_view.dart';
import 'write_prescription_view.dart';

/// كل التنقل بين شاشات الدكتور في مكان واحد.
class DoctorRoutes {
  DoctorRoutes._();

  static Future<T?> _push<T>(BuildContext context, Widget page) =>
      Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

  static void notifications(BuildContext context) =>
      _push(context, const DoctorNotificationsView());

  /// بتحمّل جدول الدكتور من الباك اند أول ما تتفتح
  static void availability(BuildContext context) => _push(
        context,
        BlocProvider(
          create: (_) => DoctorSettingsCubit()..loadSchedules(),
          child: const ManageAvailabilityView(),
        ),
      );

  static void payments(BuildContext context) =>
      _push(context, const DoctorPaymentsView());

  /// بتحفظ في الباك اند وبعدها بتحدّث البروفايل في الشاشات التانية
  static void editProfile(BuildContext context, {DoctorProfile? profile}) {
    final doctorCubit = context.read<DoctorCubit>();
    _push(
      context,
      BlocProvider(
        create: (_) => DoctorSettingsCubit(),
        child: Builder(
          builder: (ctx) => EditDoctorProfileView(
            profile: profile,
            onSave: (draft) async {
              final error = await ctx.read<DoctorSettingsCubit>().updateProfile(draft);
              if (error == null) doctorCubit.loadDashboard();
              return error;
            },
          ),
        ),
      ),
    );
  }

  static void chat(
    BuildContext context, {
    required String name,
    String subtitle = 'Patient · Online',
  }) =>
      _push(context, ChatView(name: name, subtitle: subtitle));

  static void videoConsultation(
    BuildContext context, {
    required String patientName,
    VoidCallback? onEnd,
  }) =>
      _push(context,
          DoctorVideoConsultationView(patientName: patientName, onEnd: onEnd));

  static void prescription(
    BuildContext context, {
    required String patientName,
    String? appointmentId,
  }) =>
      _push(context,
          WritePrescriptionView(patientName: patientName, appointmentId: appointmentId));

  static void medicalReport(
    BuildContext context, {
    required String patientName,
    String? appointmentId,
  }) =>
      _push(context,
          MedicalReportView(patientName: patientName, appointmentId: appointmentId));
}