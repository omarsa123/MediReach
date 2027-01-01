import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../data/models/payment_transaction.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.transaction});

  final PaymentTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    return Row(
      children: [
        Icon(
          t.isIncome ? Icons.south_west : Icons.north_east,
          size: 22,
          color: AppColors.dashAccent,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.dashTitle,
                ),
              ),
              const SizedBox(height: 2),
              Text(t.dateLabel,
                  style: const TextStyle(fontSize: 11, color: AppColors.dashText)),
            ],
          ),
        ),
        Text(
          '${t.isIncome ? '+' : '−'}EGP ${formatMoney(t.amount)}',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: t.isIncome ? const Color(0xFF20B486) : AppColors.dashMuted,
          ),
        ),
      ],
    );
  }
}
