import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:warang/app/camera/capture_camera.dart';
import 'package:warang/app/theme/tokens.dart';

/// Recorded `start` call on [FakeCaptureCamera].
class FakeStartCall {
  const FakeStartCall({
    required this.lens,
    required this.flash,
    required this.requestPermission,
  });

  final CameraLens lens;
  final CaptureFlash flash;
  final bool requestPermission;
}

/// Deterministic [CaptureCamera] fake for widget tests and visual goldens.
///
/// Records every lifecycle and control call, lets tests control the next
/// emitted [CaptureCameraStatus], draws a stable test-card preview, and writes
/// a valid fixture JPEG into a temp directory on [takePhoto].
class FakeCaptureCamera implements CaptureCamera {
  FakeCaptureCamera({
    this.tempDirectory,
    this.initialStatus = CaptureCameraStatus.ready,
    this.initialHasRequestedPermission = false,
    this.availableLenses = const [CameraLens.back, CameraLens.front],
    this.minZoom = 0.5,
    this.maxZoom = 4.0,
    this.previewAspectRatio = 16 / 9,
    this.previewBuilder,
    this.startCompleter,
    this.photoBytes,
  }) : _hasRequestedPermission = initialHasRequestedPermission,
       _nextStatus = initialStatus;

  final Directory? tempDirectory;
  final CaptureCameraStatus initialStatus;
  final bool initialHasRequestedPermission;
  @override
  final List<CameraLens> availableLenses;
  @override
  final double minZoom;
  @override
  final double maxZoom;
  @override
  final double? previewAspectRatio;
  final Widget Function(CameraLens lens, double zoom)? previewBuilder;
  final List<int>? photoBytes;

  /// Optional completer to pause [start] in [CaptureCameraStatus.starting].
  Completer<void>? startCompleter;

  final StreamController<CaptureCameraStatus> _statusController =
      StreamController<CaptureCameraStatus>.broadcast();

  CaptureCameraStatus _currentStatus = CaptureCameraStatus.starting;
  CaptureCameraStatus _nextStatus;
  bool _hasRequestedPermission;
  CameraLens _lens = CameraLens.back;
  CaptureFlash _flash = CaptureFlash.off;
  double _zoom = 1.0;
  bool _running = false;
  int _shotCount = 0;

  final List<FakeStartCall> startCalls = [];
  int stopCalls = 0;
  int takePhotoCalls = 0;
  int openSettingsCalls = 0;
  bool failNextPhoto = false;
  final List<double> zoomCalls = [];
  final List<Offset> focusCalls = [];
  final List<CaptureFlash> flashCalls = [];
  final List<String> createdPhotoPaths = [];

  bool get isRunning => _running;

  /// Configures the status that the next [start] call will emit.
  void setNextStatus(CaptureCameraStatus next, {bool? hasRequestedPermission}) {
    _nextStatus = next;
    if (hasRequestedPermission != null) {
      _hasRequestedPermission = hasRequestedPermission;
    }
  }

  /// Pushes a status immediately on the stream (for mid-use failure tests).
  void emitStatus(CaptureCameraStatus next, {bool? hasRequestedPermission}) {
    if (hasRequestedPermission != null) {
      _hasRequestedPermission = hasRequestedPermission;
    }
    _currentStatus = next;
    _running = next == CaptureCameraStatus.ready;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  @override
  CameraLens get lens => _lens;

  @override
  CaptureFlash get flash => _flash;

  @override
  double get zoom => _zoom;

  @override
  bool get hasRequestedPermission => _hasRequestedPermission;

  @override
  CaptureCameraStatus get currentStatus => _currentStatus;

  @override
  Stream<CaptureCameraStatus> get status => _statusController.stream;

  @override
  Widget get preview =>
      previewBuilder?.call(_lens, _zoom) ??
      _TestCardPreview(lens: _lens, zoom: _zoom);

  @override
  Future<void> start({
    CameraLens lens = CameraLens.back,
    CaptureFlash flash = CaptureFlash.off,
    bool requestPermission = false,
  }) async {
    _lens = lens;
    _flash = flash;
    _zoom = 1.0.clamp(minZoom, maxZoom);
    if (requestPermission) {
      _hasRequestedPermission = true;
    }
    startCalls.add(
      FakeStartCall(
        lens: lens,
        flash: flash,
        requestPermission: requestPermission,
      ),
    );
    _currentStatus = CaptureCameraStatus.starting;
    if (!_statusController.isClosed) {
      _statusController.add(CaptureCameraStatus.starting);
    }

    final gate = startCompleter;
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }

    _currentStatus = _nextStatus;
    _running = _nextStatus == CaptureCameraStatus.ready;
    if (!_statusController.isClosed) {
      _statusController.add(_nextStatus);
    }
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _running = false;
  }

  @override
  Future<XFile?> takePhoto() async {
    takePhotoCalls++;
    if (failNextPhoto) {
      failNextPhoto = false;
      return null;
    }
    await stop();
    _shotCount++;
    final dir =
        tempDirectory ?? Directory.systemTemp.createTempSync('warang_fake_');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final filePath = p.join(dir.path, 'fake_shot_$_shotCount.jpg');
    final bytes = photoBytes ?? _defaultFixtureJpeg(_shotCount);
    File(filePath).writeAsBytesSync(bytes);
    createdPhotoPaths.add(filePath);
    return XFile(filePath);
  }

  @override
  Future<void> setZoom(double zoom) async {
    _zoom = zoom.clamp(minZoom, maxZoom);
    zoomCalls.add(_zoom);
  }

  @override
  Future<void> setFocusPoint(Offset point) async {
    focusCalls.add(Offset(point.dx.clamp(0.0, 1.0), point.dy.clamp(0.0, 1.0)));
  }

  @override
  Future<void> setFlash(CaptureFlash flash) async {
    _flash = flash;
    flashCalls.add(flash);
  }

  @override
  Future<bool> openSettings() async {
    openSettingsCalls++;
    return true;
  }

  @override
  Future<void> dispose() async {
    _running = false;
    if (!_statusController.isClosed) {
      await _statusController.close();
    }
  }
}

List<int> _defaultFixtureJpeg(int seed) {
  final image = img.Image(width: 160, height: 120);
  final top = img.ColorRgb8(44, 128, 178);
  final bottom = img.ColorRgb8(236, 188, 114);
  for (var y = 0; y < image.height; y++) {
    final t = y / image.height;
    final color = img.ColorRgb8(
      (top.r * (1 - t) + bottom.r * t).round(),
      (top.g * (1 - t) + bottom.g * t).round(),
      (top.b * (1 - t) + bottom.b * t).round(),
    );
    for (var x = 0; x < image.width; x++) {
      image.setPixel(x, y, color);
    }
  }
  return img.encodeJpg(image);
}

/// Deterministic horizon test card drawn by [FakeCaptureCamera.preview] so
/// viewfinder goldens show realistic framing without camera hardware.
class _TestCardPreview extends StatelessWidget {
  const _TestCardPreview({required this.lens, required this.zoom});

  final CameraLens lens;
  final double zoom;

  @override
  Widget build(BuildContext context) {
    final palette = lens == CameraLens.back
        ? const [
            Color(0xFF285E9C),
            Color(0xFF5A97DB),
            Color(0xFF2FA7A0),
            Color(0xFFFBE7BE),
          ]
        : const [
            Color(0xFF6A4BB0),
            Color(0xFF9B7FD6),
            Color(0xFFF2909F),
            Color(0xFFFBE7BE),
          ];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette,
          stops: const [0.0, 0.45, 0.72, 1.0],
        ),
      ),
      child: CustomPaint(
        painter: _HorizonTestCardPainter(zoom: zoom),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _HorizonTestCardPainter extends CustomPainter {
  const _HorizonTestCardPainter({required this.zoom});

  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final sunRadius = (size.shortestSide * 0.11 * zoom.clamp(0.5, 2.0));
    final sunCenter = Offset(size.width * 0.68, size.height * 0.34);
    canvas.drawCircle(
      sunCenter,
      sunRadius,
      Paint()..color = WarangColors.accent.withValues(alpha: 0.9),
    );
    final hillPath = Path()
      ..moveTo(0, size.height * 0.68)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.52,
        size.width * 0.56,
        size.height * 0.64,
      )
      ..quadraticBezierTo(
        size.width * 0.82,
        size.height * 0.74,
        size.width,
        size.height * 0.58,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      hillPath,
      Paint()..color = WarangColors.lightInk.withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant _HorizonTestCardPainter oldDelegate) =>
      oldDelegate.zoom != zoom;
}
