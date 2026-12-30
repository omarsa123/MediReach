import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/doctor_payment.dart';
import '../../data/models/payment_transaction.dart' show formatMoney;
import '../../widgets/load_error_view.dart';
import '../../widgets/payment_tile.dart';
import '../../widgets/screen_header.dart';
import '../cubit/load_cubit.dart';
import '../cubit/load_state.dart';
import 'doctor_routes.dart';

typedef _PaymentsCubit = LoadCubit<List<DoctorPayment>>;

/// لازم تتفتح من DoctorRoutes.payments (فيها BlocProvider)
class DoctorPaymentsView extends StatelessWidget {
  const DoctorPaymentsView({super.key});

  void _soon(BuildContext context, String what) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$what is coming soon')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: BlocBuilder<_PaymentsCubit, LoadState<List<DoctorPayment>>>(
          builder: (context, state) {
            final payments = state.data;

            if (payments == null) {
              return state.status == LoadStatus.failure
                  ? LoadErrorView(
                      message: state.message,
                      onRetry: context.read<_PaymentsCubit>().load,
                    )
                  : const Center(child: CircularProgressIndicator());
            }

            final received =
                payments.where((p) => p.isPaid).fold<double>(0, (s, p) => s + p.amount);
            final pending =
                payments.where((p) => p.isPending).fold<double>(0, (s, p) => s + p.amount);

            return RefreshIndicator(
              onRefresh: context.read<_PaymentsCubit>().load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  ScreenHeader(
                    title: 'Payments',
                    onBellTap: () => DoctorRoutes.notifications(context),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.dashAccent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total received',
                            style: TextStyle(fontSize: 12, color: Color(0xFFC9F4EF))),
                        const SizedBox(height: 6),
                        Text(
                          'EGP ${formatMoney(received)}',
                          style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'EGP ${formatMoney(pending)} pending',
                          style: const TextStyle(fontSize: 11, color: Color(0xFFC9F4EF)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Material(
                          color: AppColors.dashActionBg,
                          borderRadius: BorderRadius.circular(8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _soon(context, 'Withdrawals'),
                            child: const SizedBox(
                              height: 48,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.account_balance_wallet_outlined,
                                      size: 20, color: AppColors.dashValue),
                                  SizedBox(width: 8),
                                  Text('Withdraw funds',
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.dashValue)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _soon(context, 'Bank details'),
                          child: Container(
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.dashBorder),
                            ),
                            child: const Text('Bank details',
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.dashValue)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Recent transactions',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.dashTitle),
                  ),
                  const SizedBox(height: 16),
                  if (payments.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text('No transactions yet',
                            style: TextStyle(fontSize: 14, color: AppColors.dashText)),
                      ),
                    )
                  else
                    for (final p in payments) ...[
                      PaymentTile(payment: p),
                      const SizedBox(height: 22),
                    ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}