import 'package:flutter/material.dart';
import '../theme/patient_ui_theme.dart';

enum PatientSnackBarType { success, error, info }

class PatientSnackBar {
  PatientSnackBar._();

  static void show(
    BuildContext context, {
    required String message,
    PatientSnackBarType type = PatientSnackBarType.info,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    final (icon, color) = switch (type) {
      PatientSnackBarType.success => (Icons.check_circle_outline_rounded, const Color(0xFF21865B)),
      PatientSnackBarType.error => (Icons.error_outline_rounded, const Color(0xFFB54747)),
      PatientSnackBarType.info => (Icons.info_outline_rounded, PatientUiTheme.primary),
    };

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF202B35),
          elevation: 5,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              Icon(icon, color: color, size: 21),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
