import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../../core/network/api_client.dart';
import '../../../../core/services/user_preferences.dart';
import '../../../../core/storage/token_storage.dart';
import '../models/chat_message_model.dart';

/// Connection / policy state for an appointment chat (matches backend codes).
enum ChatConnectionStatus {
  idle,
  connecting,
  ready,
  waitingForDoctor,
  windowClosed,
  forbidden,
  notFound,
  disconnected,
  error,
}

/// Socket.IO client for the existing backend chat contract.
/// Events used by the server (do not change without backend update):
/// - client → `join_appointment` { appointmentId }
/// - client → `send_message` { appointmentId, message }
/// - server → `chat_history`, `receive_message`, `error`, `user_joined`
class ChatSocketService {
  ChatSocketService({required this.appointmentId});

  final String appointmentId;

  final _messages = StreamController<ChatMessage>.broadcast();
  final _history = StreamController<List<ChatMessage>>.broadcast();
  final _errors = StreamController<String>.broadcast();
  final _status = StreamController<ChatConnectionStatus>.broadcast();

  io.Socket? _socket;
  String _userId = '';
  bool _disposed = false;
  bool _isReady = false;
  ChatConnectionStatus _currentStatus = ChatConnectionStatus.idle;
  Future<void>? _connectFuture;
  String? _lastError;

  Stream<ChatMessage> get messages => _messages.stream;
  Stream<List<ChatMessage>> get history => _history.stream;
  Stream<String> get errors => _errors.stream;
  Stream<ChatConnectionStatus> get status => _status.stream;

  bool get isConnected => _socket?.connected == true;
  bool get isReady => isConnected && _isReady;
  ChatConnectionStatus get currentStatus => _currentStatus;
  String? get lastError => _lastError;
  String get userId => _userId;

  /// Backend accepts number or string; prefer int when possible.
  Object get _payloadAppointmentId =>
      int.tryParse(appointmentId) ?? appointmentId;

  void _emitStatus(ChatConnectionStatus value, {String? error}) {
    _currentStatus = value;
    _lastError = error;
    _isReady = value == ChatConnectionStatus.ready;
    if (!_status.isClosed) _status.add(value);
    if (error != null && error.trim().isNotEmpty && !_errors.isClosed) {
      _errors.add(error.trim());
    }
  }

  Future<void> connect() {
    if (_disposed) return Future<void>.value();
    if (_socket != null && _socket!.connected) {
      // Already live — re-join room in case we missed history.
      _socket!.emit('join_appointment', {
        'appointmentId': _payloadAppointmentId,
      });
      return Future<void>.value();
    }
    _connectFuture ??= _createConnection();
    return _connectFuture!;
  }

  Future<void> _createConnection() async {
    _emitStatus(ChatConnectionStatus.connecting);

    final token = await TokenStorage().getAccessToken();
    final user = await UserPreferences.getUserInfo();
    _userId = (user['userId'] ?? '').toString();

    if (_disposed) return;

    if (token == null || token.trim().isEmpty || _userId.isEmpty) {
      _emitStatus(
        ChatConnectionStatus.error,
        error: 'Your session is missing. Please sign in again.',
      );
      _connectFuture = null;
      return;
    }

    final base = Uri.parse(ApiClient.defaultBaseUrl);
    final socket = io.io(
      '${base.scheme}://${base.authority}',
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .setAuth({'token': token.trim()})
          .enableReconnection()
          .setReconnectionAttempts(15)
          .setReconnectionDelay(800)
          .setReconnectionDelayMax(6000)
          .build(),
    );
    _socket = socket;

    socket.onConnect((_) {
      if (_disposed) return;
      _emitStatus(ChatConnectionStatus.connecting);
      socket.emit('join_appointment', {
        'appointmentId': _payloadAppointmentId,
      });
    });

    socket.on('chat_history', (data) {
      if (_disposed) return;
      if (data is! List) {
        _emitStatus(
          ChatConnectionStatus.error,
          error: 'The server returned an invalid chat history.',
        );
        return;
      }

      final parsed = <ChatMessage>[];
      for (final row in data) {
        if (row is Map) {
          parsed.add(
            ChatMessage.fromJson(Map<String, dynamic>.from(row), _userId),
          );
        }
      }
      parsed.sort((a, b) {
        final ad = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final c = ad.compareTo(bd);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

      _emitStatus(ChatConnectionStatus.ready);
      if (!_history.isClosed) _history.add(parsed);
    });

    socket.on('receive_message', (data) {
      if (_disposed || data is! Map) return;
      if (!_messages.isClosed) {
        _messages.add(
          ChatMessage.fromJson(Map<String, dynamic>.from(data), _userId),
        );
      }
    });

    socket.on('error', (data) {
      if (_disposed) return;
      final message = data is Map ? data['message']?.toString() : null;
      final code = data is Map ? data['code']?.toString() : null;
      final text = (message?.trim().isNotEmpty == true)
          ? message!.trim()
          : 'Chat request failed. Please try again.';

      switch (code) {
        case 'WAITING_FOR_PROVIDER':
          _emitStatus(ChatConnectionStatus.waitingForDoctor, error: text);
          break;
        case 'CHAT_WINDOW_CLOSED':
          _emitStatus(ChatConnectionStatus.windowClosed, error: text);
          break;
        case 'FORBIDDEN':
          _emitStatus(ChatConnectionStatus.forbidden, error: text);
          break;
        case 'NOT_FOUND':
          _emitStatus(ChatConnectionStatus.notFound, error: text);
          break;
        default:
          // Keep ready if we already joined and this is a send failure, etc.
          if (_currentStatus != ChatConnectionStatus.ready) {
            _emitStatus(ChatConnectionStatus.error, error: text);
          } else if (!_errors.isClosed) {
            _errors.add(text);
          }
          break;
      }
    });

    socket.onConnectError((err) {
      if (_disposed) return;
      _emitStatus(
        ChatConnectionStatus.error,
        error: 'Could not connect to chat. Check your internet connection.',
      );
    });

    socket.onDisconnect((_) {
      if (_disposed) return;
      _isReady = false;
      _emitStatus(
        ChatConnectionStatus.disconnected,
        error: 'Chat disconnected. Reconnecting…',
      );
    });

    socket.onReconnect((_) {
      if (_disposed) return;
      _emitStatus(ChatConnectionStatus.connecting);
      socket.emit('join_appointment', {
        'appointmentId': _payloadAppointmentId,
      });
    });

    socket.connect();
  }

  /// Re-attempt join (useful when patient was waiting for doctor).
  void retryJoin() {
    if (_disposed) return;
    final socket = _socket;
    if (socket == null || !socket.connected) {
      _connectFuture = null;
      connect();
      return;
    }
    _emitStatus(ChatConnectionStatus.connecting);
    socket.emit('join_appointment', {
      'appointmentId': _payloadAppointmentId,
    });
  }

  /// Sends only after the room is ready. Returns false if not ready.
  bool send(String message) {
    final value = message.trim();
    if (value.isEmpty) return false;

    final socket = _socket;
    if (socket == null || !socket.connected || !_isReady) {
      final reason = switch (_currentStatus) {
        ChatConnectionStatus.waitingForDoctor =>
          'Waiting for the doctor to open the chat.',
        ChatConnectionStatus.windowClosed =>
          'Chat window is closed for this appointment.',
        ChatConnectionStatus.connecting =>
          'Still connecting. Please wait a moment.',
        _ => 'Chat is not ready yet.',
      };
      if (!_errors.isClosed) _errors.add(reason);
      return false;
    }

    socket.emit('send_message', {
      'appointmentId': _payloadAppointmentId,
      'message': value,
    });
    return true;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _isReady = false;
    _currentStatus = ChatConnectionStatus.idle;

    final socket = _socket;
    _socket = null;
    _connectFuture = null;

    if (socket != null) {
      socket.off('chat_history');
      socket.off('receive_message');
      socket.off('error');
      socket.off('user_joined');
      socket.disconnect();
      socket.dispose();
    }

    await _messages.close();
    await _history.close();
    await _errors.close();
    await _status.close();
  }
}
