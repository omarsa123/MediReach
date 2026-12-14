import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/payment_transaction.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/transaction_tile.dart';
import 'doctor_routes.dart';

class DoctorPaymentsView extends StatelessWidget {
  const DoctorPaymentsView({
    super.key,
    this.balance = DoctorBalance.sample, // TODO: من الـ API
    this.transactions = PaymentTransaction.samples,
  });

  final DoctorBalance balance;
  final List<PaymentTransaction> transactions;

  void _soon(BuildContext context, String what) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$what is coming soon')));
  }

  @override
  Widget build(BuildContext context) {
    final up = balance.changePercent >= 0;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView(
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
                  const Text(
                    'Available balance',
                    style: TextStyle(fontSize: 12, color: Color(0xFFC9F4EF)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'EGP ${formatMoney(balance.available)}',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${up ? '+' : '−'}${balance.changePercent.abs()}% from last month',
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Recent transactions',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dashTitle,
                  ),
                ),
                TextButton(
                  onPressed: () => _soon(context, 'Full history'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.dashAccent,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('View all',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (transactions.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text('No transactions yet',
                      style: TextStyle(fontSize: 14, color: AppColors.dashText)),
                ),
              )
            else
              for (final t in transactions) ...[
                TransactionTile(transaction: t),
                const SizedBox(height: 22),
              ],
          ],
        ),
      ),
    );
  }
}
