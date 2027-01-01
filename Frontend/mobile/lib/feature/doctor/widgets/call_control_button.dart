import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

/// زرار دايري لأزرار المكالمة (ميكروفون / كاميرا / إنهاء...)
class CallControlButton extends StatelessWidget {
  const CallControlButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.backgroundColor = AppColors.callPanel,
    this.size = 56,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color backgroundColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: 24, color: Colors.white),
        ),
      ),
    );
  }
}