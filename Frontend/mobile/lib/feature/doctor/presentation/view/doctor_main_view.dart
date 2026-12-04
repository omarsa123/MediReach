import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/patient_details_model.dart';
import '../../widgets/doctor_buttom_nav.dart';
import '../cubit/doctor_cubit.dart';
import '../cubit/doctor_state.dart';
import 'doctor_appointments_view.dart';
import 'doctor_dashboard_view.dart';
import 'doctor_messages_view.dart';
import 'doctor_patient_details_view.dart';
import 'doctor_profile_view.dart';

/// الشاشة الأساسية للدكتور: بتحتفظ بالـ bottom nav وبتبدّل بين التابات
class DoctorMainView extends StatefulWidget {
  const DoctorMainView({super.key});

  @override
  State<DoctorMainView> createState() => _DoctorMainViewState();
}

class _DoctorMainViewState extends State<DoctorMainView> {
  int _currentIndex = 0;

  void _goTo(int i) => setState(() => _currentIndex = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          DoctorDashboardView(
            onSeeAll: () => _goTo(1),
            onMyPatients: () => _goTo(2),
          ), // 0 Home
          DoctorAppointmentsView(onBack: () => _goTo(0)), // 1 Appointments
          const DoctorPatientDetailsView(
            patient: PatientDetailsModel.sample, // TODO: قايمة المرضى
          ), // 2 Patients
          DoctorMessagesView(onBack: () => _goTo(0)), // 3 Messages → ChatView
          BlocBuilder<DoctorCubit, DoctorState>(
            buildWhen: (a, b) => a.profile != b.profile,
            builder: (_, state) => DoctorProfileView(profile: state.profile),
          ), // 4 Profile
        ],
      ),
      bottomNavigationBar: DoctorBottomNav(
        currentIndex: _currentIndex,
        onTap: _goTo,
      ),
    );
  }
}
