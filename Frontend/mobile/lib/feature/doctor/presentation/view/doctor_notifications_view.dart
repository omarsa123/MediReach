import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/doctor_notification.dart';
import '../../data/repositories/doctor_repository.dart';
import '../../widgets/load_error_view.dart';
import '../../widgets/notification_tile.dart';
import '../../widgets/screen_header.dart';
import '../cubit/load_cubit.dart';
import '../cubit/load_state.dart';

typedef _NotificationsCubit = LoadCubit<List<DoctorNotification>>;

/// لازم تتفتح من DoctorRoutes.notifications (فيها BlocProvider)
class DoctorNotificationsView extends StatefulWidget {
  const DoctorNotificationsView({super.key});

  @override
  State<DoctorNotificationsView> createState() => _DoctorNotificationsViewState();
}

class _DoctorNotificationsViewState extends State<DoctorNotificationsView> {
  final _repo = DoctorRepository();

  Future<void> _markRead(List<DoctorNotification> items, DoctorNotification n) async {
    if (n.isRead) return;
    final cubit = context.read<_NotificationsCubit>();
    cubit.update([for (final i in items) i.id == n.id ? i.copyWith(isRead: true) : i]);
    try {
      await _repo.markNotificationRead(n.id);
    } catch (_) {
      cubit.load(); // لو فشل نرجّع الحالة الصح من السيرفر
    }
  }

  Future<void> _markAll(List<DoctorNotification> items) async {
    final cubit = context.read<_NotificationsCubit>();
    cubit.update([for (final i in items) i.copyWith(isRead: true)]);
    try {
      await _repo.markAllNotificationsRead();
    } catch (_) {
      cubit.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: BlocBuilder<_NotificationsCubit, LoadState<List<DoctorNotification>>>(
          builder: (context, state) {
            final items = state.data;

            if (items == null) {
              return state.status == LoadStatus.failure
                  ? LoadErrorView(
                      message: state.message,
                      onRetry: context.read<_NotificationsCubit>().load,
                    )
                  : const Center(child: CircularProgressIndicator());
            }

            final children = <Widget>[];
            String? lastGroup;
            for (var i = 0; i < items.length; i++) {
              final n = items[i];
              if (n.group != lastGroup) {
                children.add(Padding(
                  padding: EdgeInsets.only(top: lastGroup == null ? 0 : 18, bottom: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(n.group,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.dashTitle)),
                      if (lastGroup == null)
                        TextButton(
                          onPressed: () => _markAll(items),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.dashAccent,
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Mark all as read',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                ));
                lastGroup = n.group;
              }
              children.add(NotificationTile(notification: n, onTap: () => _markRead(items, n)));
              if (i + 1 < items.length && items[i + 1].group == n.group) {
                children.add(const Divider(height: 1, color: AppColors.dashBorder));
              }
            }

            return RefreshIndicator(
              onRefresh: context.read<_NotificationsCubit>().load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  const ScreenHeader(title: 'Notifications', showBell: false),
                  const SizedBox(height: 20),
                  if (items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Center(
                        child: Text('No notifications yet',
                            style: TextStyle(fontSize: 14, color: AppColors.dashText)),
                      ),
                    )
                  else
                    ...children,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}