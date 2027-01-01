import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/auth/presentation/cubit/auth_cubit.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/dashboard_stats.dart';
import '../../data/models/doctor_profile.dart';
import '../../widgets/overview_card.dart';
import '../../widgets/profile_menu_tile.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/user_avatar.dart';
import 'doctor_routes.dart';

/// تاب Profile بتاع الدكتور: بياناته + الدخول لباقي الشاشات + تسجيل الخروج
class DoctorProfileView extends StatelessWidget {
  const DoctorProfileView({super.key, this.profile, this.stats});

  final DoctorProfile? profile;
  final DashboardStats? stats; // من GET providers/dashboard

  Future<void> _signOut(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will need to sign in again to use the app.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out',
                style: TextStyle(color: AppColors.dashDanger)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final navigator = Navigator.of(context);
    await context.read<AuthCubit>().logout();
    navigator.pushNamedAndRemoveUntil('/provider_login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final years = p?.experienceYears;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            ScreenHeader(
              title: 'Profile',
              showBack: false,
              onBellTap: () => DoctorRoutes.notifications(context),
            ),
            const SizedBox(height: 20),
            Center(child: UserAvatar(imagePath: p?.imageUrl, size: 96)),
            const SizedBox(height: 14),
            Center(
              child: Text(
                p?.displayName ?? 'Doctor',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dashTitle,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                p?.specialization ?? p?.providerType ?? '',
                style: const TextStyle(fontSize: 12, color: AppColors.dashText),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OverviewCard(
                    icon: Icons.people_outline,
                    value: stats == null ? '—' : '${stats!.patientCount}',
                    label: 'Patients',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OverviewCard(
                    icon: Icons.work_outline,
                    value: years == null ? '—' : '$years yrs',
                    label: 'Experience',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OverviewCard(
                    icon: Icons.star_border,
                    value: stats?.ratingLabel ?? '—',
                    label: 'Rating',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const Text(
              'About doctor',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.dashTitle,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              (p?.qualification?.isNotEmpty ?? false)
                  ? p!.qualification!
                  : 'No description added yet',
              style: const TextStyle(
                  fontSize: 13, height: 1.5, color: AppColors.dashMuted),
            ),
            const SizedBox(height: 22),
            ProfileMenuTile(
              icon: Icons.edit_outlined,
              label: 'Edit profile',
              onTap: () => DoctorRoutes.editProfile(context, profile: p),
            ),
            const SizedBox(height: 10),
            ProfileMenuTile(
              icon: Icons.calendar_month_outlined,
              label: 'My availability',
              onTap: () => DoctorRoutes.availability(context),
            ),
            const SizedBox(height: 10),
            ProfileMenuTile(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Payments',
              onTap: () => DoctorRoutes.payments(context),
            ),
            const SizedBox(height: 10),
            ProfileMenuTile(
              icon: Icons.notifications_none,
              label: 'Notifications',
              onTap: () => DoctorRoutes.notifications(context),
            ),
            const SizedBox(height: 10),
            ProfileMenuTile(
              icon: Icons.logout,
              label: 'Sign out',
              danger: true,
              onTap: () => _signOut(context),
            ),
          ],
        ),
      ),
    );
  }
}