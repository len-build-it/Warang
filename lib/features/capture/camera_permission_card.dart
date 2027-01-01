import 'package:flutter/material.dart';

import '../../app/camera/capture_camera.dart';
import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';
import '../maya/maya_companion.dart';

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

  /// Gala asks with its own camera, sleeps while the camera is off, and is
  /// dizzy when it did not start.
  MayaPose get _pose => switch (status) {
    CaptureCameraStatus.denied => MayaPose.idle,
    CaptureCameraStatus.permanentlyDenied ||
    CaptureCameraStatus.restricted => MayaPose.sleepy,
    CaptureCameraStatus.failed ||
    CaptureCameraStatus.starting ||
    CaptureCameraStatus.ready => MayaPose.dizzy,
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
    final size = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    // Upright, the card stays below the Close pill, which grows with the
    // text. Sideways, the pill is beside it.
    final clear = size.width > size.height ? 0.0 : 54 + 14 * textScale;
    return Padding(
      padding: EdgeInsets.only(
        top: clear,
        // Large text needs the room; centring matters less there.
        bottom: textScale > 1.3 ? 0 : clear,
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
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
                  Center(
                    child: ExcludeSemantics(
                      child: MayaFigure(
                        pose: _pose,
                        size: size.height < 500 || textScale > 1.3 ? 72 : 112,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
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
      ),
    );
  }
}
