import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../../data/files/photo_store.dart';
import 'capture_camera.dart';

/// Whether stills captured on the front lens are flipped horizontally before
/// saving so the photo matches the mirrored preview (FEAT-008 C-2).
///
/// Flip to `false` if on-device testing shows CameraX already outputs mirrored
/// front-lens stills.
const bool kFlipFrontCameraStillsHorizontally = true;

/// Real [CaptureCamera] backed by Flutter's official `camera` plugin
/// (`camera_android_camerax` on Android) and `permission_handler` for camera
/// permission state only (FEAT-008 D-2).
class CameraxCaptureCamera implements CaptureCamera {
  CameraController? _controller;
  List<CameraDescription> _descriptions = const [];
  final StreamController<CaptureCameraStatus> _statusController =
      StreamController<CaptureCameraStatus>.broadcast();

  CaptureCameraStatus _currentStatus = CaptureCameraStatus.starting;
  CameraLens _lens = CameraLens.back;
  CaptureFlash _flash = CaptureFlash.off;
  List<CameraLens> _availableLenses = const [CameraLens.back];
  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  double _zoom = 1.0;
  bool _hasRequestedPermission = false;
  bool _disposed = false;
  int _generation = 0;

  @override
  List<CameraLens> get availableLenses => _availableLenses;

  @override
  CameraLens get lens => _lens;

  @override
  CaptureFlash get flash => _flash;

  @override
  double get minZoom => _minZoom;

  @override
  double get maxZoom => _maxZoom;

  @override
  double get zoom => _zoom;

  @override
  bool get hasRequestedPermission => _hasRequestedPermission;

  @override
  CaptureCameraStatus get currentStatus => _currentStatus;

  @override
  Stream<CaptureCameraStatus> get status => _statusController.stream;

  @override
  Widget get preview {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(color: Colors.black);
    }
    return CameraPreview(controller);
  }

  @override
  double? get previewAspectRatio {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return null;
    final ratio = controller.value.aspectRatio;
    return ratio > 0 ? ratio : null;
  }

  void _emit(CaptureCameraStatus next) {
    if (_disposed) return;
    _currentStatus = next;
    _statusController.add(next);
  }

  @override
  Future<void> start({
    CameraLens lens = CameraLens.back,
    CaptureFlash flash = CaptureFlash.off,
    bool requestPermission = false,
  }) async {
    if (_disposed) return;
    final token = ++_generation;
    _lens = lens;
    _flash = flash;
    _emit(CaptureCameraStatus.starting);

    await _disposeController();
    if (_disposed || token != _generation) return;

    try {
      final permitted = await _ensurePermission(
        requestPermission: requestPermission,
        token: token,
      );
      if (!permitted || _disposed || token != _generation) return;

      if (_descriptions.isEmpty) {
        _descriptions = await availableCameras();
      }
      if (_disposed || token != _generation) return;

      if (_descriptions.isEmpty) {
        _emit(CaptureCameraStatus.failed);
        return;
      }

      final lenses = <CameraLens>[];
      if (_descriptions.any(
        (d) => d.lensDirection == CameraLensDirection.back,
      )) {
        lenses.add(CameraLens.back);
      }
      if (_descriptions.any(
        (d) => d.lensDirection == CameraLensDirection.front,
      )) {
        lenses.add(CameraLens.front);
      }
      _availableLenses = lenses.isEmpty ? const [CameraLens.back] : lenses;

      final targetDirection = _lens == CameraLens.front
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final selected = _descriptions.firstWhere(
        (d) => d.lensDirection == targetDirection,
        orElse: () => _descriptions.first,
      );
      _lens = selected.lensDirection == CameraLensDirection.front
          ? CameraLens.front
          : CameraLens.back;

      final controller = CameraController(
        selected,
        ResolutionPreset.max,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      _controller = controller;
      await controller.initialize();
      if (_disposed || token != _generation) {
        await controller.dispose();
        if (identical(_controller, controller)) _controller = null;
        return;
      }

      await _readZoomBounds(controller);
      if (_disposed || token != _generation) return;
      await _applyFlash(controller, _flash);
      if (_disposed || token != _generation) return;
      _zoom = 1.0.clamp(_minZoom, _maxZoom);
      try {
        await controller.setZoomLevel(_zoom);
      } on CameraException catch (_) {
        // Some front lenses report fixed zoom and reject setZoomLevel.
      }

      _emit(CaptureCameraStatus.ready);
    } on CameraException catch (e) {
      if (_disposed || token != _generation) return;
      await _disposeController();
      _emit(_mapCameraException(e));
    } on Object catch (_) {
      if (_disposed || token != _generation) return;
      await _disposeController();
      _emit(CaptureCameraStatus.failed);
    }
  }

  Future<bool> _ensurePermission({
    required bool requestPermission,
    required int token,
  }) async {
    var status = await ph.Permission.camera.status;
    if (_disposed || token != _generation) return false;

    if (status.isGranted || status.isLimited) {
      return true;
    }
    if (status.isPermanentlyDenied) {
      _hasRequestedPermission = true;
      _emit(CaptureCameraStatus.permanentlyDenied);
      return false;
    }
    if (status.isRestricted) {
      _hasRequestedPermission = true;
      _emit(CaptureCameraStatus.restricted);
      return false;
    }

    // F3: On Android show Warang's explainer card before invoking the system
    // permission prompt. On iOS, the system prompt appears directly.
    final isAndroid = !kIsWeb && Platform.isAndroid;
    if (!requestPermission && isAndroid) {
      _emit(CaptureCameraStatus.denied);
      return false;
    }

    _hasRequestedPermission = true;
    status = await ph.Permission.camera.request();
    if (_disposed || token != _generation) return false;

    if (status.isGranted || status.isLimited) {
      return true;
    }
    if (status.isPermanentlyDenied) {
      _emit(CaptureCameraStatus.permanentlyDenied);
      return false;
    }
    if (status.isRestricted) {
      _emit(CaptureCameraStatus.restricted);
      return false;
    }
    _emit(CaptureCameraStatus.denied);
    return false;
  }

  Future<void> _readZoomBounds(CameraController controller) async {
    try {
      final min = await controller.getMinZoomLevel();
      final max = await controller.getMaxZoomLevel();
      if (min.isFinite && max.isFinite && max >= min && min > 0) {
        _minZoom = min;
        _maxZoom = max;
        return;
      }
    } on CameraException catch (_) {
      // Fall back to fixed 1.0x zoom if unsupported.
    }
    _minZoom = 1.0;
    _maxZoom = 1.0;
  }

  Future<void> _applyFlash(
    CameraController controller,
    CaptureFlash flash,
  ) async {
    final mode = switch (flash) {
      CaptureFlash.off => FlashMode.off,
      CaptureFlash.auto => FlashMode.auto,
      CaptureFlash.on => FlashMode.always,
    };
    try {
      await controller.setFlashMode(mode);
    } on CameraException catch (_) {
      // Front lenses and some devices do not support flash modes.
    }
  }

  CaptureCameraStatus _mapCameraException(CameraException e) {
    switch (e.code) {
      case 'CameraAccessDenied':
        _hasRequestedPermission = true;
        return CaptureCameraStatus.denied;
      case 'CameraAccessDeniedWithoutPrompt':
        _hasRequestedPermission = true;
        return CaptureCameraStatus.permanentlyDenied;
      case 'CameraAccessRestricted':
        _hasRequestedPermission = true;
        return CaptureCameraStatus.restricted;
      default:
        return CaptureCameraStatus.failed;
    }
  }

  @override
  Future<void> stop() async {
    _generation++;
    await _disposeController();
  }

  Future<void> _disposeController() async {
    final controller = _controller;
    _controller = null;
    if (controller == null) return;
    try {
      await controller.dispose();
    } on Object catch (_) {
      // Best-effort cleanup; never throw during teardown.
    }
  }

  @override
  Future<XFile?> takePhoto() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return null;
    final activeLens = _lens;
    try {
      final raw = await controller.takePicture();
      // R-7: release the camera hardware immediately after capture so the
      // device camera indicator turns off right away.
      await stop();

      final tempDir = await getTemporaryDirectory();
      final captureDir = Directory(p.join(tempDir.path, 'warang_capture'));
      if (!captureDir.existsSync()) {
        captureDir.createSync(recursive: true);
      }
      final outPath = p.join(
        captureDir.path,
        'shot_${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      final rawFile = File(raw.path);

      if (activeLens == CameraLens.front &&
          kFlipFrontCameraStillsHorizontally) {
        final rawBytes = await rawFile.readAsBytes();
        final flipped = await _flipFrontCapture(rawBytes);
        await File(outPath).writeAsBytes(flipped ?? rawBytes, flush: true);
      } else {
        await rawFile.copy(outPath);
      }

      if (rawFile.path != outPath) {
        try {
          await rawFile.delete();
        } on Object catch (_) {}
      }
      return XFile(outPath);
    } on CameraException catch (e) {
      await stop();
      _emit(_mapCameraException(e));
      return null;
    } on Object catch (_) {
      await stop();
      _emit(CaptureCameraStatus.failed);
      return null;
    }
  }

  @override
  Future<void> setZoom(double zoom) async {
    final clamped = zoom.clamp(_minZoom, _maxZoom);
    _zoom = clamped;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      await controller.setZoomLevel(clamped);
    } on CameraException catch (_) {}
  }

  @override
  Future<void> setFocusPoint(Offset point) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final clamped = Offset(point.dx.clamp(0.0, 1.0), point.dy.clamp(0.0, 1.0));
    try {
      await controller.setFocusPoint(clamped);
    } on CameraException catch (_) {}
    try {
      await controller.setExposurePoint(clamped);
    } on CameraException catch (_) {}
  }

  @override
  Future<void> setFlash(CaptureFlash flash) async {
    _flash = flash;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    await _applyFlash(controller, flash);
  }

  @override
  Future<bool> openSettings() async {
    try {
      return await ph.openAppSettings();
    } on Object catch (_) {
      return false;
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await stop();
    await _statusController.close();
  }
}

Future<Uint8List?> _flipFrontCapture(Uint8List rawBytes) async {
  // For oversized front-camera captures (>30 MP), downscale via subsampled
  // native decode before flipping so we never allocate an unbounded buffer.
  final downscaled = await PhotoStore.trySubsampledDecodeToRgba(rawBytes);
  if (downscaled != null) {
    return Isolate.run(
      () => _flipRgbaHorizontally(
        downscaled.rgba,
        downscaled.width,
        downscaled.height,
      ),
    );
  }
  return Isolate.run(() => _flipHorizontally(rawBytes));
}

Uint8List? _flipRgbaHorizontally(Uint8List rgba, int width, int height) {
  final image = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  final flipped = img.flipHorizontal(image);
  return Uint8List.fromList(img.encodeJpg(flipped, quality: 92));
}

Uint8List? _flipHorizontally(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final oriented = img.bakeOrientation(decoded);
  final flipped = img.flipHorizontal(oriented);
  return Uint8List.fromList(img.encodeJpg(flipped, quality: 92));
}
