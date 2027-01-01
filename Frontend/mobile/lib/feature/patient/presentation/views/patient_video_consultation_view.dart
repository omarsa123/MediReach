import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:livekit_client/livekit_client.dart';

import '../../view_model/patient_cubit.dart';

/// Patient-side LiveKit room. The provider side is intentionally untouched.
class PatientVideoConsultationView extends StatefulWidget {
  const PatientVideoConsultationView({
    super.key,
    required this.appointmentId,
    required this.providerName,
  });

  final String appointmentId;
  final String providerName;

  @override
  State<PatientVideoConsultationView> createState() =>
      _PatientVideoConsultationViewState();
}

class _PatientVideoConsultationViewState
    extends State<PatientVideoConsultationView> {
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  Timer? _statusTimer;
  bool _loading = true;
  bool _connecting = false;
  bool _sessionStarted = false;
  bool _micEnabled = true;
  bool _cameraEnabled = true;
  bool _connected = false;
  bool _closed = false;
  String? _error;

@override
void initState() {
  super.initState();

  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    _prepareVideo();
  });
}

  Future<void> _prepareVideo() async {
    try {
      final accepted = await _showRecordingConsent();
      if (!mounted) return;
      if (accepted != true) {
        Navigator.pop(context);
        return;
      }

      final cubit = context.read<PatientCubit>();
      await cubit.giveVideoRecordingConsent(widget.appointmentId);
      final roomData = await cubit.getVideoRoomToken(widget.appointmentId);

      final token = (roomData['token'] ?? '').toString();
      final wsUrl = (roomData['wsUrl'] ?? '').toString();
      if (token.isEmpty || wsUrl.isEmpty) {
        throw StateError('The video server did not return a valid room token.');
      }

      _sessionStarted = roomData['sessionStarted'] == true;
      final room = Room(
        roomOptions: const RoomOptions(
          adaptiveStream: true,
          dynacast: true,
        ),
      );
      final listener = room.createListener();

      listener
        ..on<RoomConnectedEvent>((_) {
          if (mounted) {
            setState(() {
              _connected = true;
              _loading = false;
              _connecting = false;
            });
          }
        })
        ..on<RoomDisconnectedEvent>((_) {
          if (mounted && !_closed) {
            setState(() {
              _connected = false;
              _error = 'The video connection was closed.';
            });
          }
        })
        ..on<ParticipantConnectedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<ParticipantDisconnectedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<TrackSubscribedEvent>((_) {
          if (mounted) setState(() {});
        })
        ..on<TrackUnsubscribedEvent>((_) {
          if (mounted) setState(() {});
        });

      _room = room;
      _listener = listener;
      await room.connect(wsUrl, token);

      // Patient joins and waits. The provider starts the recorded session.
      await room.localParticipant?.setMicrophoneEnabled(true);
      await room.localParticipant?.setCameraEnabled(true);
      if (!mounted) return;
      setState(() {
        _connected = true;
        _loading = false;
      });
      _startStatusPolling();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _connecting = false;
        _error = _friendlyError(error);
      });
    }
  }

  Future<bool?> _showRecordingConsent() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Recording consent'),
        content: const Text(
          'This online consultation is recorded for medical documentation. '
          'Do you consent to recording and want to continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Decline'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('I agree'),
          ),
        ],
      ),
    );
  }

  String _friendlyError(Object error) {
    final value = error.toString();
    if (value.contains('VIDEO_WINDOW_CLOSED') ||
        value.contains('Video session opens') ||
        value.contains('window has closed')) {
      return value.replaceFirst('Exception: ', '');
    }
    if (value.contains('RECORDING_CONSENT_REQUIRED')) {
      return 'Recording consent is required before joining the consultation.';
    }
    if (value.contains('VIDEO_NOT_AVAILABLE_FOR_DELIVERY_MODE')) {
      return 'Video is available only for online appointments.';
    }
    return value.replaceFirst('Exception: ', '');
  }

  void _startStatusPolling() {
    _statusTimer?.cancel();
    _statusTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      if (!mounted || _closed) return;
      try {
        final status = await context
            .read<PatientCubit>()
            .getVideoSessionStatus(widget.appointmentId);
        final started = status['sessionStarted'] == true;
        if (mounted && started != _sessionStarted) {
          setState(() => _sessionStarted = started);
        }
      } catch (_) {
        // A temporary status request failure must not disconnect the LiveKit room.
      }
    });
  }

  VideoTrack? _firstVideoTrack(Participant participant) {
    for (final publication in participant.videoTrackPublications) {
      final track = publication.track;
      if (track is VideoTrack) return track;
    }
    return null;
  }

  VideoTrack? get _providerVideoTrack {
    final room = _room;
    if (room == null) return null;
    for (final participant in room.remoteParticipants.values) {
      final track = _firstVideoTrack(participant);
      if (track != null) return track;
    }
    return null;
  }

  VideoTrack? get _localVideoTrack {
    final participant = _room?.localParticipant;
    if (participant == null) return null;
    return _firstVideoTrack(participant);
  }

  Future<void> _toggleMic() async {
    final next = !_micEnabled;
    try {
      await _room?.localParticipant?.setMicrophoneEnabled(next);
      if (mounted) setState(() => _micEnabled = next);
    } catch (error) {
      if (mounted) _showMessage('Could not change microphone: $error');
    }
  }

  Future<void> _toggleCamera() async {
    final next = !_cameraEnabled;
    try {
      await _room?.localParticipant?.setCameraEnabled(next);
      if (mounted) setState(() => _cameraEnabled = next);
    } catch (error) {
      if (mounted) _showMessage('Could not change camera: $error');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _leaveRoom() async {
    _closed = true;
    _statusTimer?.cancel();
    try {
      await _room?.disconnect();
      await _room?.dispose();
    } catch (_) {}
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _closed = true;
    _statusTimer?.cancel();
    _listener?.dispose();
    _room?.disconnect();
    _room?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remoteTrack = _providerVideoTrack;
    final localTrack = _localVideoTrack;

    return Scaffold(
      backgroundColor: const Color(0xFF102326),
      appBar: AppBar(
        backgroundColor: const Color(0xFF102326),
        foregroundColor: Colors.white,
        title: const Text('Video consultation'),
        actions: [
          IconButton(
            tooltip: 'Leave consultation',
            onPressed: _leaveRoom,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      color: const Color(0xFF1B3438),
                      alignment: Alignment.center,
                      child: remoteTrack != null
                          ? VideoTrackRenderer(remoteTrack)
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircleAvatar(
                                  radius: 48,
                                  backgroundColor: Color(0xFF315256),
                                  child: Icon(Icons.person,
                                      color: Colors.white, size: 48),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  _connected
                                      ? (_sessionStarted
                                          ? 'Waiting for ${widget.providerName} video...'
                                          : 'You are in the waiting room')
                                      : 'Connecting to consultation...',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                if (_connected && !_sessionStarted) ...[
                                  const SizedBox(height: 8),
                                  const Text(
                                    'The provider will start the consultation shortly.',
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 12),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    right: 14,
                    width: 104,
                    height: 142,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Container(
                        color: const Color(0xFF315256),
                        child: _cameraEnabled && localTrack != null
                            ? VideoTrackRenderer(localTrack)
                            : const Center(
                                child: Icon(Icons.videocam_off,
                                    color: Colors.white, size: 28),
                              ),
                      ),
                    ),
                  ),
                  if (_loading || _connecting)
                    const Center(child: CircularProgressIndicator()),
                  if (_error != null)
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 22,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade900.withOpacity(.9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.white),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
              color: const Color(0xFF102326),
              child: Column(
                children: [
                  Text(
                    _connected
                        ? (_sessionStarted ? 'Consultation in progress' : 'Waiting for provider')
                        : 'Connecting...',
                    style: const TextStyle(
                        color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _control(
                        icon: _micEnabled ? Icons.mic : Icons.mic_off,
                        label: 'Microphone',
                        onTap: _toggleMic,
                      ),
                      _control(
                        icon: _cameraEnabled
                            ? Icons.videocam
                            : Icons.videocam_off,
                        label: 'Camera',
                        onTap: _toggleCamera,
                      ),
                      _control(
                        icon: Icons.call_end,
                        label: 'Leave',
                        color: Colors.red,
                        onTap: _leaveRoom,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _control({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = const Color(0xFF315256),
  }) {
    return Column(
      children: [
        IconButton.filled(
          onPressed: onTap,
          style: IconButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            fixedSize: const Size(58, 58),
          ),
          icon: Icon(icon),
        ),
        const SizedBox(height: 5),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ],
    );
  }
}
