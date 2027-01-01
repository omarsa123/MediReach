import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/chat/presentation/view/chat_view.dart';

import '../../data/models/doctor_notification.dart';
import '../../data/models/doctor_payment.dart';
import '../../data/models/doctor_profile.dart';
import '../../data/repositories/doctor_repository.dart';
import '../cubit/doctor_cubit.dart';
import '../cubit/doctor_settings_cubit.dart';
import '../cubit/load_cubit.dart';
import 'doctor_notifications_view.dart';
import 'doctor_patient_details_view.dart';
import 'doctor_payments_view.dart';
import 'doctor_video_consultation_view.dart';
import 'edit_doctor_profile_view.dart';
import 'manage_availability_view.dart';
import 'medical_report_view.dart';
import 'write_prescription_view.dart';

/// كل التنقل بين شاشات الدكتور في مكان واحد، وكل شاشة بتاخد الـ Cubit بتاعها.
class DoctorRoutes {
  DoctorRoutes._();

  static final _repo = DoctorRepository();

  static Future<T?> _push<T>(BuildContext context, Widget page) =>
      Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

  /// بينفذ الطلب وبيرجّع null لو نجح أو رسالة الخطأ (الشاشات بتعرضها في SnackBar)
  static Future<String?> _guard(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } catch (error) {
      return error.toString();
    }
  }

  static void notifications(BuildContext context) => _push(
        context,
        BlocProvider<LoadCubit<List<DoctorNotification>>>(
          create: (_) =>
              LoadCubit<List<DoctorNotification>>(_repo.getNotifications)..load(),
          child: const DoctorNotificationsView(),
        ),
      );

  static void payments(BuildContext context) => _push(
        context,
        BlocProvider<LoadCubit<List<DoctorPayment>>>(
          create: (_) => LoadCubit<List<DoctorPayment>>(_repo.getPayments)..load(),
          child: const DoctorPaymentsView(),
        ),
      );

  static void availability(BuildContext context) => _push(
        context,
        BlocProvider(
          create: (_) => DoctorSettingsCubit()..load(),
          child: const ManageAvailabilityView(),
        ),
      );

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

  static void patient(BuildContext context, String patientId) =>
      _push(context, DoctorPatientLoader(patientId: patientId));

  /// الشات في الباك اند (socket.io) مربوط بالموعد. appointmentId جاهز لما نوصّل الـ socket.
  static void chat(
    BuildContext context, {
    required String name,
    String subtitle = 'Patient · Online',
    required String appointmentId,
  }) =>
      _push(context, ChatView(name: name, subtitle: subtitle, appointmentId: appointmentId));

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
      _push(
        context,
        WritePrescriptionView(
          patientName: patientName,
          appointmentId: appointmentId,
          onSave: (draft) async {
            if (appointmentId == null) return 'Open this from an appointment first';
            return _guard(() => _repo.createPrescription(appointmentId, draft));
          },
        ),
      );

  static void medicalReport(
    BuildContext context, {
    required String patientName,
    String? appointmentId,
    String? patientId,
  }) =>
      _push(
        context,
        MedicalReportView(
          patientName: patientName,
          appointmentId: appointmentId,
          onSave: (draft) async {
            if (appointmentId == null || patientId == null) {
              return 'Open this from an appointment first';
            }
            return _guard(() => _repo.createMedicalNote(
                  appointmentId: appointmentId,
                  patientId: patientId,
                  draft: draft,
                ));
          },
        ),
      );
}