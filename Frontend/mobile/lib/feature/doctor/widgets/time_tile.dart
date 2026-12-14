import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

/// مربع الساعة (From / To) بيفتح time picker
class TimeTile extends StatelessWidget {
  const TimeTile({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.dashStatBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.dashBorder),
        ),
        child: Row(
          children: [
            const Icon(Icons.access_time, size: 20, color: AppColors.dashValue),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.dashTitle)),
                const SizedBox(height: 2),
                Text(value,
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.dashText)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
