import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/patient_summary.dart';
import '../../widgets/load_error_view.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/user_avatar.dart';
import '../cubit/load_cubit.dart';
import '../cubit/load_state.dart';
import 'doctor_routes.dart';

typedef _PatientsCubit = LoadCubit<List<PatientSummary>>;

/// تاب Patients: قايمة مرضى الدكتور (من الباك اند)، وكل مريض بيفتح تفاصيله.
/// لازم تتفتح جوه DoctorMainView (هو اللي بيوفّر الـ LoadCubit).
class DoctorPatientsView extends StatefulWidget {
  const DoctorPatientsView({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<DoctorPatientsView> createState() => _DoctorPatientsViewState();
}

class _DoctorPatientsViewState extends State<DoctorPatientsView> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            children: [
              ScreenHeader(
                title: 'My patients',
                onBack: widget.onBack,
                onBellTap: () => DoctorRoutes.notifications(context),
              ),
              const SizedBox(height: 20),
              TextField(
                onChanged: (v) => setState(() => _query = v),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search patients...',
                  hintStyle: const TextStyle(fontSize: 13, color: AppColors.dashText),
                  prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.dashText),
                  filled: true,
                  fillColor: AppColors.dashStatBg,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppColors.dashBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppColors.dashBorder),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: BlocBuilder<_PatientsCubit, LoadState<List<PatientSummary>>>(
                  builder: (context, state) {
                    final all = state.data;
                    if (all == null) {
                      return state.status == LoadStatus.failure
                          ? LoadErrorView(
                              message: state.message,
                              onRetry: context.read<_PatientsCubit>().load,
                            )
                          : const Center(child: CircularProgressIndicator());
                    }

                    final q = _query.trim().toLowerCase();
                    final items = all
                        .where((p) => q.isEmpty || p.name.toLowerCase().contains(q))
                        .toList();

                    return RefreshIndicator(
                      onRefresh: context.read<_PatientsCubit>().load,
                      child: items.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: const [
                                SizedBox(height: 120),
                                Center(
                                  child: Text('No patients yet',
                                      style: TextStyle(fontSize: 14, color: AppColors.dashText)),
                                ),
                              ],
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              itemCount: items.length,
                              itemBuilder: (_, i) => _PatientTile(
                                patient: items[i],
                                onTap: () => DoctorRoutes.patient(context, items[i].id),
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

class _PatientTile extends StatelessWidget {
  const _PatientTile({required this.patient, required this.onTap});

  final PatientSummary patient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = patient;
    final visits = '${p.appointmentCount} visit${p.appointmentCount == 1 ? '' : 's'}';

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.dashBorder)),
        ),
        child: Row(
          children: [
            const UserAvatar(size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.dashTitle)),
                  const SizedBox(height: 3),
                  Text(
                    [if (p.subtitle.isNotEmpty) p.subtitle, visits].join(' · '),
                    style: const TextStyle(fontSize: 12, color: AppColors.dashText),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 20, color: AppColors.dashMuted),
          ],
        ),
      ),
    );
  }
}