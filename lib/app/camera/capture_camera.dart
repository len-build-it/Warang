import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'camerax_capture_camera.dart';

/// Lifecycle and permission state of the in-app capture camera (FEAT-008 D-1).
enum CaptureCameraStatus {
  starting,
  ready,
  denied,
  permanentlyDenied,
  restricted,
  failed,
}

/// Which physical camera lens is active.
enum CameraLens { back, front }

/// Flash mode for still capture.
enum CaptureFlash { off, auto, on }

/// Small camera seam that [CaptureScreen] talks to, keeping the `camera`
/// plugin behind a testable boundary (FEAT-008 D-1).
abstract class CaptureCamera {
  /// Starts or restarts the camera with [lens] and [flash].
  ///
  /// When [requestPermission] is true, prompts the user for camera permission
  /// if it has not been granted yet.
  Future<void> start({
    CameraLens lens = CameraLens.back,
    CaptureFlash flash = CaptureFlash.off,
    bool requestPermission = false,
  });

  /// Releases the underlying camera hardware immediately.
  Future<void> stop();

  /// Captures a still JPEG, stops the camera, and returns the temp file.
  Future<XFile?> takePhoto();

  /// Sets the zoom ratio, clamped to `[minZoom, maxZoom]`.
  Future<void> setZoom(double zoom);

  /// Sets focus and exposure at a normalized `[0, 1] x [0, 1]` viewport point.
  Future<void> setFocusPoint(Offset point);

  /// Updates the flash mode while the camera is active.
  Future<void> setFlash(CaptureFlash flash);

  /// Opens the app's system settings page so the user can enable the camera.
  Future<bool> openSettings();

  /// Lenses reported by the device (for example `[back, front]`).
  List<CameraLens> get availableLenses;

  /// Active lens.
  CameraLens get lens;

  /// Active flash mode.
  CaptureFlash get flash;

  /// Minimum supported zoom factor (typically `1.0` or `0.5`).
  double get minZoom;

  /// Maximum supported zoom factor.
  double get maxZoom;

  /// Current zoom factor.
  double get zoom;

  /// Whether the user has already been prompted for permission in this flow.
  ///
  /// Distinguishes the first-use explainer (F3) from the denied-once state (F4)
  /// while keeping [CaptureCameraStatus] to its six spec values.
  bool get hasRequestedPermission;

  /// Latest emitted camera status.
  CaptureCameraStatus get currentStatus;

  /// Stream of status transitions.
  Stream<CaptureCameraStatus> get status;

  /// Live preview widget to display inside the viewfinder.
  Widget get preview;

  /// Sensor aspect ratio (`width / height` in landscape, `> 1`), matching
  /// `CameraController.value.aspectRatio`, or `null` when not yet initialized.
  double? get previewAspectRatio;

  /// Disposes stream resources when the provider scope tears down.
  Future<void> dispose();
}

/// Provides the in-app camera implementation. Tests override this with
/// `FakeCaptureCamera`.
final captureCameraProvider = Provider<CaptureCamera>((ref) {
  final camera = CameraxCaptureCamera();
  ref.onDispose(() {
    unawaited(camera.dispose());
  });
  return camera;
});
