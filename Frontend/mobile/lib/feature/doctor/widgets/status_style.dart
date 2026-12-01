import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../data/models/appointment_status.dart';

/// ألوان كل حالة (للـ chip والكارت)
extension AppointmentStatusStyle on AppointmentStatus {
  Color get color => switch (this) {
        AppointmentStatus.pending => AppColors.dashPending,
        AppointmentStatus.confirmed => AppColors.dashAccent,
        AppointmentStatus.inProgress => AppColors.dashValue,
        AppointmentStatus.completed => AppColors.dashMuted,
        AppointmentStatus.cancelled => AppColors.dashDanger,
      };

  Color get background => switch (this) {
        AppointmentStatus.pending => const Color(0xFFFEF3DF),
        AppointmentStatus.confirmed => AppColors.dashChipBg,
        AppointmentStatus.inProgress => AppColors.dashChipBg,
        AppointmentStatus.completed => AppColors.dashStatBg,
        AppointmentStatus.cancelled => AppColors.dashDangerBg,
      };
}
