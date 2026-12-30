import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/dashboard_stats.dart';
import '../../data/models/doctor_payment.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/dashboard_header.dart';
import '../../widgets/load_error_view.dart';
import '../../widgets/overview_card.dart';
import '../../widgets/quick_action_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/welcome_banner.dart';
import '../cubit/doctor_cubit.dart';
import '../cubit/doctor_state.dart';
import '../cubit/load_cubit.dart';
import '../cubit/load_state.dart';
import 'doctor_appointment_details_view.dart';
import 'doctor_routes.dart';

/// لازم تتفتح جوه DoctorMainView (هو اللي بيوفّر LoadCubit للإحصائيات والمدفوعات)
class DoctorDashboardView extends StatefulWidget {
  const DoctorDashboardView({super.key, this.onSeeAll, this.onMyPatients});

  /// "See all" بتنقل لتاب المواعيد
  final VoidCallback? onSeeAll;

  /// "My patients" بتنقل لتاب المرضى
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

  Future<void> _refreshAll() async {
    context.read<LoadCubit<DashboardStats>>().load();
    context.read<LoadCubit<List<DoctorPayment>>>().load();
    await context.read<DoctorCubit>().loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DoctorCubit>();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        // لما حالة موعد تتغير (Accept / Complete...) بنحدّث الإحصائيات والأرباح
        child: BlocListener<DoctorCubit, DoctorState>(
          listenWhen: (a, b) =>
              a.appointments.isNotEmpty && a.appointments != b.appointments,
          listener: (context, _) {
            context.read<LoadCubit<DashboardStats>>().load();
            context.read<LoadCubit<List<DoctorPayment>>>().load();
          },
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
                onRefresh: _refreshAll,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: [
                    DashboardHeader(
                      onBellTap: () => DoctorRoutes.notifications(context),
                    ),
                    const SizedBox(height: 24),
                    WelcomeBanner(
                      doctorName: state.profile?.displayName ?? 'Doctor',
                      imagePath: state.profile?.imageUrl,
                      onBellTap: () => DoctorRoutes.notifications(context),
                    ),
                    const SizedBox(height: 24),
                    const SectionHeader(title: 'Today’s overview'),
                    const SizedBox(height: 14),
                    _Overview(state: state),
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
                          style: TextStyle(fontSize: 14, color: AppColors.dashText),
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
                            onTap: () => DoctorRoutes.availability(context),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: QuickActionButton(
                            icon: Icons.people_outline,
                            label: 'My patients',
                            onTap: widget.onMyPatients ?? () {},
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
      ),
    );
  }
}

/// الكروت التلاتة: عدد مواعيد النهاردة (من السيرفر) والمرضى والأرباح
class _Overview extends StatelessWidget {
  const _Overview({required this.state});

  final DoctorState state;

  @override
  Widget build(BuildContext context) {
    final stats =
        context.select<LoadCubit<DashboardStats>, DashboardStats?>((c) => c.state.data);
    final payments = context
        .select<LoadCubit<List<DoctorPayment>>, List<DoctorPayment>?>((c) => c.state.data);

    final earnings = (payments ?? const <DoctorPayment>[])
        .where((p) => p.isPaid && p.isToday)
        .fold<double>(0, (sum, p) => sum + p.amount);

    return Row(
      children: [
        Expanded(
          child: OverviewCard(
            icon: Icons.calendar_month_outlined,
            value: '${stats?.todayCount ?? state.todayCount}',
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
            value: 'EGP ${earnings.toStringAsFixed(0)}',
            label: 'Earnings',
          ),
        ),
      ],
    );
  }
}