import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

/// رسالة خطأ + زرار Retry (لما التحميل يفشل ومفيش داتا قديمة نعرضها)
class LoadErrorView extends StatelessWidget {
  const LoadErrorView({super.key, required this.message, required this.onRetry});

  final String? message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined,
                size: 44, color: AppColors.dashMuted),
            const SizedBox(height: 12),
            Text(
              message ?? 'Something went wrong',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: AppColors.dashText),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: onRetry,
              child: const Text('Retry',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.dashAccent)),
            ),
          ],
        ),
      ),
    );
  }
}
