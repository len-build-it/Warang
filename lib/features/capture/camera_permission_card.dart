import 'package:flutter/material.dart';

import '../../app/camera/capture_camera.dart';
import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';

/// Clay card rendered over the dark viewfinder backdrop for camera permission
/// and startup failure states (FEAT-008 F3 and F4).
class CameraPermissionCard extends StatelessWidget {
  const CameraPermissionCard({
    super.key,
    required this.status,
    required this.hasRequestedPermission,
    required this.onPrimary,
    required this.onFallback,
  });

  final CaptureCameraStatus status;
  final bool hasRequestedPermission;
  final VoidCallback onPrimary;
  final VoidCallback onFallback;

  String get _message => switch (status) {
    CaptureCameraStatus.denied when !hasRequestedPermission =>
      'Warang uses your camera to take photos here, without leaving the app. '
          'Photos stay on this phone.',
    CaptureCameraStatus.denied => "Warang can't use the camera yet.",
    CaptureCameraStatus.permanentlyDenied || CaptureCameraStatus.restricted =>
      'Camera is off for Warang in your phone settings.',
    CaptureCameraStatus.failed ||
    CaptureCameraStatus.starting ||
    CaptureCameraStatus.ready => "The camera didn't start.",
  };

  String get _primaryLabel => switch (status) {
    CaptureCameraStatus.denied => 'Allow camera',
    CaptureCameraStatus.permanentlyDenied ||
    CaptureCameraStatus.restricted => 'Open settings',
    CaptureCameraStatus.failed ||
    CaptureCameraStatus.starting ||
    CaptureCameraStatus.ready => 'Try again',
  };

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: ClaySurface(
            depth: ClayDepth.clay2,
            borderRadius: BorderRadius.circular(WarangRadius.card),
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: WarangIcon(
                    WarangGlyphs.capture,
                    size: 32,
                    selected: true,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _message,
                  textAlign: TextAlign.center,
                  style: WarangType.bodyL.copyWith(color: neutrals.ink),
                ),
                const SizedBox(height: 22),
                WarangButton.primary(
                  label: _primaryLabel,
                  onPressed: onPrimary,
                ),
                const SizedBox(height: 12),
                WarangButton.quiet(
                  label: "Use my phone's camera",
                  onPressed: onFallback,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
