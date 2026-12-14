import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/doctor/presentation/view/doctor_routes.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/appointment_model.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/load_error_view.dart';
import '../../widgets/overview_card.dart';
import '../../widgets/quick_action_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/welcome_banner.dart';
import '../cubit/doctor_cubit.dart';
import '../cubit/doctor_state.dart';
import 'doctor_appointment_details_view.dart';

class DoctorDashboardView extends StatefulWidget {
const DoctorDashboardView({super.key, this.onSeeAll, this.onMyPatients});
  /// "See all" بتنقل لتاب المواعيد (DoctorMainView بيبعتها)
  final VoidCallback? onSeeAll;
  final VoidCallback? onMyPatients;

  @override
  State<DoctorDashboardView> createState() => _DoctorDashboardViewState();
}

class _DoctorDashboardViewState extends State<DoctorDashboardView> {
  @override
  void initState() {
    super.initState();
    context.read<DoctorCubit>().loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DoctorCubit>();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: BlocBuilder<DoctorCubit, DoctorState>(
          builder: (context, state) {
            if (!state.hasData && state.status == DoctorStatus.failure) {
              return LoadErrorView(
                message: state.message,
                onRetry: cubit.loadDashboard,
              );
            }
            if (!state.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final next = state.nextUp.take(3).toList();

            return RefreshIndicator(
              onRefresh: cubit.loadDashboard,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  DashboardHeader(onBellTap: () => DoctorRoutes.notifications(context)),
                  const SizedBox(height: 24),
                  WelcomeBanner(
                    doctorName: state.profile?.displayName ?? 'Doctor',
                    imagePath: state.profile?.imageUrl, onBellTap: () => DoctorRoutes.notifications(context)
                    ),
                  const SizedBox(height: 24),
                  const SectionHeader(title: 'Today’s overview'),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OverviewCard(
                          icon: Icons.calendar_month_outlined,
                          value: '${state.todayCount}',
                          label: 'Appointments',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OverviewCard(
                          icon: Icons.people_outline,
                          value: '${state.todayPatients}',
                          label: 'Patients',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OverviewCard(
                          icon: Icons.account_balance_wallet_outlined,
                          value: 'EGP ${state.todayEarnings.toStringAsFixed(0)}',
                          label: 'Earnings',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SectionHeader(
                    title: 'Upcoming appointments',
                    actionLabel: 'See all',
                    onActionTap: widget.onSeeAll,
                  ),
                  const SizedBox(height: 14),
                  if (next.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No upcoming appointments',
                        style:
                            TextStyle(fontSize: 14, color: AppColors.dashText),
                      ),
                    )
                  else
                    for (final a in next) ...[
                      AppointmentCard(
                        appointment: AppointmentModel.fromAppointment(a),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                DoctorAppointmentDetailsView(appointmentId: a.id),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                  const SizedBox(height: 10),
                  const SectionHeader(title: 'Quick actions'),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: QuickActionButton(
                          icon: Icons.calendar_today_outlined,
                          label: 'Availability',
                          onTap: () => DoctorRoutes.availability(context),   // Availability
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: QuickActionButton(
                          icon: Icons.people_outline,
                          label: 'My patients',
                          onTap: widget.onMyPatients ?? () {}, // TODO: محتاج endpoint من الباك اند
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
