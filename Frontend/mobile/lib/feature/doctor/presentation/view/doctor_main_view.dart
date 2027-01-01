import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/appointment_status.dart';
import '../../data/models/conversation_preview.dart';
import '../../data/models/dashboard_stats.dart';
import '../../data/models/doctor_payment.dart';
import '../../data/models/patient_summary.dart';
import '../../data/repositories/doctor_repository.dart';
import '../../widgets/doctor_buttom_nav.dart';
import '../cubit/doctor_cubit.dart';
import '../cubit/doctor_state.dart';
import '../cubit/load_cubit.dart';
import '../cubit/load_state.dart';
import 'doctor_appointments_view.dart';
import 'doctor_dashboard_view.dart';
import 'doctor_messages_view.dart';
import 'doctor_patients_view.dart';
import 'doctor_profile_view.dart';
import '../../../chat/data/services/unread_chat_tracker.dart';

/// الشاشة الأساسية للدكتور: بتحتفظ بالـ bottom nav وبتبدّل بين التابات،
/// وبتوفّر الإحصائيات والمدفوعات وقايمة المرضى لباقي التابات.
class DoctorMainView extends StatefulWidget {
  const DoctorMainView({super.key});

  @override
  State<DoctorMainView> createState() => _DoctorMainViewState();
}

class _DoctorMainViewState extends State<DoctorMainView> {
  final _repo = DoctorRepository();
  int _currentIndex = 0;

  void _goTo(int i) => setState(() => _currentIndex = i);

  /// الشات في الباك اند مربوط بالموعد، فكل موعد (مش ملغي) = محادثة
  List<ConversationPreview> _conversations(DoctorState s) {
    final list = s.appointments
        .where((a) => a.status == AppointmentStatus.confirmed ||
            a.status == AppointmentStatus.inProgress ||
            a.status == AppointmentStatus.completed)
        .toList()
      ..sort((a, b) => b.startDateTime.compareTo(a.startDateTime));
    UnreadChatTracker.instance.start(list.map((a) => a.id));
    return [
      for (final a in list.take(30))
        ConversationPreview(
          id: a.id,
          name: a.patientName,
          lastMessage: '${a.typeLabel} · ${a.shortDateLabel}',
          timeLabel: '${a.date.day}/${a.date.month}',
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<LoadCubit<DashboardStats>>(
          create: (_) => LoadCubit<DashboardStats>(_repo.getDashboardStats)..load(),
        ),
        BlocProvider<LoadCubit<List<DoctorPayment>>>(
          create: (_) => LoadCubit<List<DoctorPayment>>(_repo.getPayments)..load(),
        ),
        BlocProvider<LoadCubit<List<PatientSummary>>>(
          create: (_) => LoadCubit<List<PatientSummary>>(_repo.getPatients)..load(),
        ),
      ],
      child: Scaffold(
        backgroundColor: Colors.white,
        body: IndexedStack(
          index: _currentIndex,
          children: [
            DoctorDashboardView(
              onSeeAll: () => _goTo(1),
              onMyPatients: () => _goTo(2),
            ), // 0 Home
            DoctorAppointmentsView(onBack: () => _goTo(0)), // 1 Appointments
            DoctorPatientsView(onBack: () => _goTo(0)), // 2 Patients
            BlocBuilder<DoctorCubit, DoctorState>(
              buildWhen: (a, b) => a.appointments != b.appointments,
              builder: (_, state) => DoctorMessagesView(
                conversations: _conversations(state),
                onBack: () => _goTo(0),
              ),
            ), // 3 Messages → ChatView
            BlocBuilder<DoctorCubit, DoctorState>(
              buildWhen: (a, b) => a.profile != b.profile,
              builder: (context, state) => BlocBuilder<LoadCubit<DashboardStats>,
                  LoadState<DashboardStats>>(
                builder: (_, stats) =>
                    DoctorProfileView(profile: state.profile, stats: stats.data),
              ),
            ), // 4 Profile
          ],
        ),
        bottomNavigationBar: ValueListenableBuilder<Map<String, int>>(
          valueListenable: UnreadChatTracker.instance.unreadByAppointment,
          builder: (_, unread, __) => DoctorBottomNav(
            currentIndex: _currentIndex,
            onTap: _goTo,
            unreadMessages: unread.values.fold<int>(0, (sum, value) => sum + value),
          ),
        ),
      ),
    );
  }
}