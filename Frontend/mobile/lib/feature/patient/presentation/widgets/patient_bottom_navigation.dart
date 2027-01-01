import 'package:flutter/material.dart';

import '../theme/patient_ui_theme.dart';
import '../../../chat/data/services/unread_chat_tracker.dart';

class PatientBottomNavigation extends StatelessWidget {
  const PatientBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, int>>(
      valueListenable: UnreadChatTracker.instance.unreadByAppointment,
      builder: (context, unread, _) {
      final count = unread.values.fold<int>(0, (sum, value) => sum + value);
      return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      backgroundColor: Colors.white,
      indicatorColor: PatientUiTheme.softPrimary,
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home_rounded, color: PatientUiTheme.primary),
          label: 'Home',
        ),
        NavigationDestination(
          icon: const Icon(Icons.search_rounded),
          selectedIcon: const Icon(Icons.search_rounded, color: PatientUiTheme.primary),
          label: 'Search',
        ),
        NavigationDestination(
          icon: const Icon(Icons.calendar_month_outlined),
          label: 'Bookings',
        ),
        NavigationDestination(
          icon: _MessagesNavIcon(count: count),
          label: 'Messages',
        ),
        NavigationDestination(
          icon: const Icon(Icons.person_outline_rounded),
          label: 'Profile',
        ),
      ],
    );
      },
    );
  }
}

class _MessagesNavIcon extends StatelessWidget {
  const _MessagesNavIcon({required this.count});
  final int count;
  @override Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [const Icon(Icons.chat_bubble_outline_rounded), if (count > 0) Positioned(right: -11, top: -8, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), decoration: const BoxDecoration(color: Color(0xFFE53935), shape: BoxShape.circle), child: Text(count > 99 ? '99+' : '$count', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800))))]);
}
