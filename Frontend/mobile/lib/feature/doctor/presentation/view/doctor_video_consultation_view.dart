import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../widgets/call_control_button.dart';
import '../../widgets/user_avatar.dart';

/// واجهة مكالمة الدكتور. الفيديو الحقيقي (Agora / WebRTC) بيتحط في
/// remoteVideo و localVideo، ولحد ما يتربط بيظهر شكل بديل.
class DoctorVideoConsultationView extends StatefulWidget {
  const DoctorVideoConsultationView({
    super.key,
    required this.patientName,
    this.remoteVideo,
    this.localVideo,
    this.onEnd,
  });

  final String patientName;
  final Widget? remoteVideo; // فيديو المريض
  final Widget? localVideo; // الكاميرا بتاعتك (الصورة الصغيرة)
  final VoidCallback? onEnd; // مثلاً: تغيير حالة الموعد لـ Completed

  @override
  State<DoctorVideoConsultationView> createState() =>
      _DoctorVideoConsultationViewState();
}

class _DoctorVideoConsultationViewState
    extends State<DoctorVideoConsultationView> {
  late final Timer _timer;
  int _seconds = 0;
  bool _muted = false;
  bool _cameraOff = false;
  bool _speakerOn = true;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String get _elapsed {
    final m = (_seconds ~/ 60).toString().padLeft(2, '0');
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _endCall() {
    widget.onEnd?.call();
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.dashBanner,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(Icons.arrow_back,
                        size: 24, color: Colors.white),
                  ),
                  const SizedBox(width: 14),
                  const Text(
                    'Video consultation',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: widget.remoteVideo ??
                        Container(
                          color: AppColors.callPanel,
                          alignment: Alignment.center,
                          child: UserAvatar(size: 140),
                        ),
                  ),
                  // الكاميرا بتاعتك
                  Positioned(
                    top: 12,
                    right: 16,
                    child: Container(
                      width: 96,
                      height: 128,
                      decoration: BoxDecoration(
                        color: AppColors.dashBanner,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: widget.localVideo ??
                          const Center(
                            child: Text(
                              'You',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white),
                            ),
                          ),
                    ),
                  ),
                  // لوحة الاسم والتحكم
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.dashBanner.withOpacity(0.0),
                            AppColors.dashBanner.withOpacity(0.92),
                            AppColors.dashBanner,
                          ],
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.patientName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Connected · $_elapsed',
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFFC5EAE8)),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              CallControlButton(
                                icon: _muted ? Icons.mic_off : Icons.mic_none,
                                backgroundColor: Colors.white24,
                                onTap: () => setState(() => _muted = !_muted),
                              ),
                              CallControlButton(
                                icon: _cameraOff
                                    ? Icons.videocam_off_outlined
                                    : Icons.videocam_outlined,
                                backgroundColor: Colors.white24,
                                onTap: () =>
                                    setState(() => _cameraOff = !_cameraOff),
                              ),
                              CallControlButton(
                                icon: Icons.call_end,
                                size: 64,
                                backgroundColor: AppColors.dashDanger,
                                onTap: _endCall,
                              ),
                              CallControlButton(
                                icon: _speakerOn
                                    ? Icons.volume_up_outlined
                                    : Icons.volume_off_outlined,
                                backgroundColor: Colors.white24,
                                onTap: () =>
                                    setState(() => _speakerOn = !_speakerOn),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}