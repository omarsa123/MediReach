import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../data/models/doctor_payment.dart';
import '../data/models/payment_transaction.dart' show formatMoney;

class PaymentTile extends StatelessWidget {
  const PaymentTile({super.key, required this.payment});

  final DoctorPayment payment;

  @override
  Widget build(BuildContext context) {
    final p = payment;
    final icon = p.isPaid
        ? Icons.south_west
        : p.isRefunded
            ? Icons.undo
            : Icons.schedule;
    final color = p.isPaid
        ? const Color(0xFF20B486)
        : p.isRefunded
            ? AppColors.dashDanger
            : AppColors.dashPending;
    final method = p.method == 'AtOrganizer' ? 'Pay at clinic' : 'Online';

    return Row(
      children: [
        Icon(icon, size: 22, color: AppColors.dashAccent),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.patientName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.dashTitle,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                [method, if (p.dateLabel.isNotEmpty) p.dateLabel].join(' · '),
                style: const TextStyle(fontSize: 11, color: AppColors.dashText),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'EGP ${formatMoney(p.amount)}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: p.isRefunded ? AppColors.dashMuted : AppColors.dashTitle,
              ),
            ),
            const SizedBox(height: 2),
            Text(p.status,
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ],
    );
  }
}