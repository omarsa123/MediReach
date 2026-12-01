import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

/// صورة دايرية: asset أو رابط (http) أو أيقونة بديلة لو مفيش صورة أو فشلت
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, this.imagePath, this.size = 52});

  final String? imagePath;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: AppColors.dashActionBg,
      child: Icon(Icons.person, size: size * 0.55, color: AppColors.dashAccent),
    );

    final path = imagePath;
    Widget child = fallback;
    if (path != null && path.isNotEmpty) {
      child = path.startsWith('http')
          ? Image.network(
              path,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            )
          : Image.asset(
              path,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            );
    }

    return ClipOval(child: SizedBox(width: size, height: size, child: child));
  }
}
