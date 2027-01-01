import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chat_message_model.dart';
import 'chat_socket_service.dart';

/// Lightweight foreground notice for a newly received chat message.
class IncomingChatNotice {
  const IncomingChatNotice({
    required this.appointmentId,
    required this.text,
    this.senderName,
  });

  final String appointmentId;
  final String text;
  final String? senderName;
}

/// Frontend-only unread tracking. Message delivery/history remains server-backed;
/// read markers and unread counters are persisted locally per appointment.
class UnreadChatTracker {
  UnreadChatTracker._();
  static final UnreadChatTracker instance = UnreadChatTracker._();

  final ValueNotifier<Map<String, int>> unreadByAppointment =
      ValueNotifier<Map<String, int>>(<String, int>{});
  final ValueNotifier<IncomingChatNotice?> incomingNotice =
      ValueNotifier<IncomingChatNotice?>(null);
  final Map<String, ChatSocketService> _connections = {};
  final Map<String, StreamSubscription> _messageSubs = {};
  final Map<String, StreamSubscription> _historySubs = {};
  final Map<String, String> _latestMessageIds = {};
  bool _initialized = false;
  final Set<String> _pendingRead = <String>{};
  final Map<String, int> _queuedUnread = <String, int>{};
  bool _unreadFlushScheduled = false;

  int get totalUnread => unreadByAppointment.value.values.fold(0, (a, b) => a + b);
  int unreadFor(String appointmentId) => unreadByAppointment.value[appointmentId] ?? 0;

  Future<void> start(Iterable<String> appointmentIds) async {
    final prefs = await SharedPreferences.getInstance();
    if (!_initialized) {
      final raw = prefs.getString('chat_unread_by_appointment');
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw) as Map<String, dynamic>;
          unreadByAppointment.value = decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
        } catch (_) {}
      }
      _initialized = true;
    }

    for (final id in appointmentIds.toSet()) {
      if (id.isEmpty || _connections.containsKey(id)) continue;
      final service = ChatSocketService(appointmentId: id);
      _connections[id] = service;
      _historySubs[id] = service.history.listen((messages) async {
        if (messages.isEmpty) return;
        final latestId = messages.last.id;
        _latestMessageIds[id] = latestId;
        if (_pendingRead.remove(id)) {
          await prefs.setString('chat_last_read_$id', latestId);
          _setUnread(id, 0);
          return;
        }
        final lastReadId = prefs.getString('chat_last_read_$id');
        // First installation establishes a baseline instead of marking the
        // entire old conversation unread.
        if (lastReadId == null) {
          await prefs.setString('chat_last_read_$id', latestId);
          return;
        }
        final index = messages.indexWhere((m) => m.id == lastReadId);
        if (index >= 0) {
          final newIncoming = messages.skip(index + 1).where((m) => !m.isMine).length;
          _setUnread(id, newIncoming);
        }
      });
      _messageSubs[id] = service.messages.listen((message) {
        _latestMessageIds[id] = message.id;
        if (!message.isMine) {
          _setUnread(id, unreadFor(id) + 1);
          incomingNotice.value = IncomingChatNotice(
            appointmentId: id,
            text: [
              if (message.senderName?.trim().isNotEmpty == true)
                message.senderName!.trim(),
              if (message.text?.trim().isNotEmpty == true)
                message.text!.trim()
              else
                'You received a new message',
            ].join(': '),
          );
        }
      });
      await service.connect();
    }
  }

  Future<void> markRead(String appointmentId) async {
    final latestId = _latestMessageIds[appointmentId];
    if (latestId == null) _pendingRead.add(appointmentId);
    if (latestId != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('chat_last_read_$appointmentId', latestId);
    }
    _setUnread(appointmentId, 0);
  }

  void _setUnread(String id, int count) {
    // Coalesce notifier writes and apply them after the current widget build.
    // This avoids notifying ValueListenableBuilder while Flutter is building.
    _queuedUnread[id] = count < 0 ? 0 : count;
    if (_unreadFlushScheduled) return;
    _unreadFlushScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _unreadFlushScheduled = false;
      if (_queuedUnread.isEmpty) return;

      final next = Map<String, int>.from(unreadByAppointment.value);
      for (final entry in _queuedUnread.entries) {
        if (entry.value <= 0) {
          next.remove(entry.key);
        } else {
          next[entry.key] = entry.value;
        }
      }
      _queuedUnread.clear();

      // Avoid unnecessary notifications when the effective value is unchanged.
      if (mapEquals(next, unreadByAppointment.value)) return;
      unreadByAppointment.value = next;
      SharedPreferences.getInstance().then((prefs) =>
          prefs.setString('chat_unread_by_appointment', jsonEncode(next)));
    });
  }
}
