import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/patient_ui_models.dart';
import '../../view_model/patient_cubit.dart';
import '../theme/patient_ui_theme.dart';
import '../widgets/patient_bottom_navigation.dart';
import 'patient_home_view.dart';
import 'find_providers_view.dart';
import 'patient_appointments_view.dart';
import 'patient_profile_view.dart';
import '../../../chat/presentation/view/chat_view.dart';
import '../../../chat/data/services/unread_chat_tracker.dart';

/// Patient conversations are appointment-based; only appointments accepted by
/// the server's chat policy are displayed here.
class PatientMessagesView extends StatefulWidget {
  const PatientMessagesView({super.key});

  @override
  State<PatientMessagesView> createState() => _PatientMessagesViewState();
}

class _PatientMessagesViewState extends State<PatientMessagesView> {
  bool _loading = true;
  String? _error;
  List<PatientAppointment> _appointments = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await context.read<PatientCubit>().getAppointments();
      if (!mounted) return;
      setState(() {
        _appointments = rows.where((a) =>
          ['confirmed', 'inprogress', 'completed'].contains(
            a.status.toLowerCase().replaceAll(' ', ''),
          )).toList()..sort((a, b) => b.date.compareTo(a.date));
        _loading = false;
      });
      await UnreadChatTracker.instance.start(_appointments.map((a) => a.id));
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  void _open(PatientAppointment a) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ChatView(
      name: a.provider.name,
      subtitle: a.provider.specialty,
      imagePath: a.provider.profilePictureUrl,
      appointmentId: a.id,
    )));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PatientUiTheme.background,
    appBar: AppBar(title: const Text('Messages', style: TextStyle(fontWeight: FontWeight.w700))),
    bottomNavigationBar: PatientBottomNavigation(
      selectedIndex: 3,
      onDestinationSelected: (i) {
        if (i == 3) return;
        final page = switch (i) {
          0 => const PatientHomeView(),
          1 => const Scaffold(body: FindProvidersView()),
          2 => const PatientAppointmentsView(),
          _ => const PatientProfileView(),
        };
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => page));
      },
    ),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Could not load conversations'),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ]))
        : _appointments.isEmpty
          ? const Center(child: Text('No available conversations yet.', style: TextStyle(color: PatientUiTheme.muted)))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _appointments.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final a = _appointments[i];
                return ValueListenableBuilder<Map<String, int>>(
                  valueListenable: UnreadChatTracker.instance.unreadByAppointment,
                  builder: (_, unread, __) {
                    final count = unread[a.id] ?? 0;
                    return Card(
                      color: count > 0 ? const Color(0xFFF0FAF8) : Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: count > 0 ? PatientUiTheme.primary.withOpacity(.45) : PatientUiTheme.border, width: count > 0 ? 1.3 : 1)),
                      child: ListTile(
                        onTap: () => _open(a),
                        leading: CircleAvatar(backgroundColor: PatientUiTheme.softPrimary, child: Text(a.provider.initials, style: const TextStyle(color: PatientUiTheme.primaryDark, fontWeight: FontWeight.w700))),
                        title: Text(a.provider.name, style: TextStyle(fontWeight: count > 0 ? FontWeight.w800 : FontWeight.w700)),
                        subtitle: Text('${a.service.title} · ${a.date.day}/${a.date.month}/${a.date.year}', style: TextStyle(fontWeight: count > 0 ? FontWeight.w600 : FontWeight.normal)),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (count > 0) _UnreadBadge(count: count),
                          const SizedBox(width: 8),
                          const Icon(Icons.chevron_right_rounded, color: PatientUiTheme.primary),
                        ]),
                      ),
                    );
                  },
                );
              },
            ),
  );
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});
  final int count;
  @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: const BoxDecoration(color: Color(0xFFE53935), shape: BoxShape.circle), child: Text(count > 99 ? '99+' : '$count', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)));
}
