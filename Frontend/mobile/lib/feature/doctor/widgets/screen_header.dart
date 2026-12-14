import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

/// سهم رجوع + عنوان + جرس. الجرس بياخد onBellTap (مثلاً يفتح الإشعارات).
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.showBack = true,
    this.showBell = true,
    this.onBack,
    this.onBellTap,
  });

  final String title;
  final bool showBack;
  final bool showBell;
  final VoidCallback? onBack;
  final VoidCallback? onBellTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (showBack) ...[
          IconButton(
            onPressed: onBack ?? () => Navigator.maybePop(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: const Icon(Icons.arrow_back,
                size: 24, color: AppColors.dashAccent),
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.dashTitle,
            ),
          ),
        ),
        if (showBell)
          IconButton(
            onPressed: onBellTap,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: const Icon(Icons.notifications_none,
                size: 26, color: AppColors.dashAccent),
          ),
      ],
    );
  }
}
