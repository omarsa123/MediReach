import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/doctor_appointment.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/appointments_tab_bar.dart';
import '../../widgets/load_error_view.dart';
import '../cubit/doctor_cubit.dart';
import '../cubit/doctor_state.dart';
import '../view/doctor_appointment_details_view.dart';
import '../view/doctor_routes.dart';

class DoctorAppointmentsView extends StatefulWidget {
  const DoctorAppointmentsView({super.key, this.onBack});

  /// الرجوع للـ Home (الشاشة جوه تاب، فمينفعش Navigator.pop)
  final VoidCallback? onBack;

  @override
  State<DoctorAppointmentsView> createState() => _DoctorAppointmentsViewState();
}

class _DoctorAppointmentsViewState extends State<DoctorAppointmentsView> {
  int _tabIndex = 0;

  static const _tabs = ['Today', 'Upcoming', 'Completed'];

  List<DoctorAppointment> _itemsFor(DoctorState state) => switch (_tabIndex) {
    0 => state.today,
    1 => state.upcoming,
    _ => state.completed,
  };

  String get _heading => switch (_tabIndex) {
    0 => DoctorAppointment.longDate(DateTime.now()),
    1 => 'Upcoming appointments',
    _ => 'Completed appointments',
  };

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DoctorCubit>();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(onBack: widget.onBack),
              const SizedBox(height: 20),
              AppointmentsTabBar(
                labels: _tabs,
                selectedIndex: _tabIndex,
                onChanged: (i) => setState(() => _tabIndex = i),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _heading,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dashTitle,
                    ),
                  ),
                  TextButton(
                    onPressed: () {}, // TODO: filter
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.dashAccent,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: BlocBuilder<DoctorCubit, DoctorState>(
                  builder: (context, state) {
                    if (!state.hasData &&
                        state.status == DoctorStatus.failure) {
                      return LoadErrorView(
                        message: state.message,
                        onRetry: cubit.loadAppointments,
                      );
                    }
                    if (!state.hasData &&
                        state.status != DoctorStatus.success) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final items = _itemsFor(state);

                    return RefreshIndicator(
                      onRefresh: cubit.loadAppointments,
                      child: items.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: const [
                                SizedBox(height: 120),
                                Center(
                                  child: Text(
                                    'No appointments here yet',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: AppColors.dashText,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 24),
                              itemCount: items.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 14),
                              itemBuilder: (context, i) => AppointmentCard(
                                appointment: AppointmentModel.fromAppointment(
                                  items[i],
                                ),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        DoctorAppointmentDetailsView(
                                          appointmentId: items[i].id,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onBack,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          icon: const Icon(
            Icons.arrow_back,
            size: 24,
            color: AppColors.dashAccent,
          ),
        ),
        const SizedBox(width: 14),
        const Text(
          'Appointments',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.dashTitle,
          ),
        ),
        const Spacer(),
        IconButton(
          onPressed: () => DoctorRoutes.notifications(context),   // مكان الـ TODO بتاع الجرس          
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          icon: const Icon(
            Icons.notifications_none,
            size: 26,
            color: AppColors.dashAccent,
          ),
        ),
      ],
    );
  }
}
