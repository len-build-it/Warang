import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';

/// Phase 1 debug-only camera plugin spike for FEAT-008.
///
/// Measures cold and warm camera start time, shutter-to-file latency, output
/// dimensions and file size, back and front orientation in portrait and
/// landscape, front-camera mirroring, and [CameraException] codes. Removed in
/// Phase 5.
class CameraSpikeScreen extends StatefulWidget {
  const CameraSpikeScreen({super.key});

  static const routeName = '/debug/camera-spike';

  @override
  State<CameraSpikeScreen> createState() => _CameraSpikeScreenState();
}

class _CameraSpikeScreenState extends State<CameraSpikeScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  CameraLensDirection _lens = CameraLensDirection.back;
  bool _starting = true;
  bool _capturing = false;
  bool _coldMeasured = false;
  int? _coldStartMs;
  int? _warmStartMs;
  int? _shutterMs;
  _SpikeShot? _lastShot;
  bool _showFullPhoto = false;
  final List<String> _logLines = [];
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_startCamera(isCold: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_stopCamera());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_startCamera(isCold: false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    final controller = _controller;
    _controller = null;
    unawaited(controller?.dispose());
    super.dispose();
  }

  void _log(String line) {
    debugPrint('[FEAT-008 SPIKE] $line');
    if (!mounted) return;
    setState(() {
      _logLines.insert(0, line);
      if (_logLines.length > 8) _logLines.removeLast();
    });
  }

  Future<void> _stopCamera() async {
    _generation++;
    final controller = _controller;
    _controller = null;
    if (mounted) {
      setState(() => _starting = true);
    }
    if (controller != null) {
      try {
        await controller.dispose();
      } on Object catch (error) {
        _log('dispose error: $error');
      }
    }
  }

  Future<void> _startCamera({required bool isCold}) async {
    final token = ++_generation;
    final stopwatch = Stopwatch()..start();

    final previous = _controller;
    _controller = null;
    if (mounted) {
      setState(() => _starting = true);
    }
    if (previous != null) {
      await previous.dispose();
    }
    if (!mounted || token != _generation) return;

    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (!mounted || token != _generation) return;
      if (_cameras.isEmpty) {
        _log('No cameras reported by availableCameras()');
        setState(() => _starting = false);
        return;
      }

      final selected = _cameras.firstWhere(
        (camera) => camera.lensDirection == _lens,
        orElse: () => _cameras.first,
      );
      _lens = selected.lensDirection;

      final controller = CameraController(
        selected,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      _controller = controller;
      await controller.initialize();
      if (!mounted || token != _generation) {
        await controller.dispose();
        return;
      }

      setState(() => _starting = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || token != _generation) return;
        stopwatch.stop();
        final elapsed = stopwatch.elapsedMilliseconds;
        setState(() {
          if (isCold && !_coldMeasured) {
            _coldStartMs = elapsed;
            _coldMeasured = true;
          } else {
            _warmStartMs = elapsed;
          }
        });
        final preview = controller.value.previewSize;
        _log(
          '${isCold ? "cold" : "warm"} start (${_lens.name}): '
          '${elapsed}ms, preview=${preview?.width.toInt()}x${preview?.height.toInt()}, '
          'sensor=${selected.sensorOrientation}deg',
        );
      });
    } on CameraException catch (e) {
      if (!mounted || token != _generation) return;
      _controller = null;
      setState(() => _starting = false);
      _log('CameraException code=${e.code} desc=${e.description}');
    } on Object catch (e) {
      if (!mounted || token != _generation) return;
      _controller = null;
      setState(() => _starting = false);
      _log('Start error: $e');
    }
  }

  Future<void> _takePhoto() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }
    setState(() => _capturing = true);
    final orientation = MediaQuery.orientationOf(context).name;
    final stopwatch = Stopwatch()..start();
    try {
      final raw = await controller.takePicture();
      stopwatch.stop();
      final shutterMs = stopwatch.elapsedMilliseconds;

      final tempDir = await getTemporaryDirectory();
      final spikeDir = Directory(p.join(tempDir.path, 'camera_spike'));
      if (!spikeDir.existsSync()) {
        spikeDir.createSync(recursive: true);
      }
      final destPath = p.join(
        spikeDir.path,
        'spike_${_lens.name}_${orientation}_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await File(raw.path).copy(destPath);
      final bytes = await File(destPath).readAsBytes();
      final meta = await Isolate.run(() => _inspectJpeg(bytes));

      if (!mounted) return;
      final shot = _SpikeShot(
        path: destPath,
        lens: _lens.name,
        orientation: orientation,
        bytes: bytes.length,
        width: meta.width,
        height: meta.height,
        exifOrientation: meta.exifOrientation,
      );
      setState(() {
        _shutterMs = shutterMs;
        _lastShot = shot;
        _capturing = false;
      });
      _log(
        'shot (${shot.lens} ${shot.orientation}): ${shutterMs}ms, '
        '${shot.width}x${shot.height}, ${(shot.bytes / 1024).toStringAsFixed(1)}KB, '
        'exif=${shot.exifOrientation}, file=${p.basename(shot.path)}',
      );
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _capturing = false);
      _log('takePicture CameraException code=${e.code} desc=${e.description}');
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _capturing = false);
      _log('takePicture error: $e');
    }
  }

  Future<void> _flipLens() async {
    final next = _lens == CameraLensDirection.back
        ? CameraLensDirection.front
        : CameraLensDirection.back;
    _lens = next;
    await _startCamera(isCold: false);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    final shot = _lastShot;

    if (_showFullPhoto && shot != null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              InteractiveViewer(
                child: Image.file(File(shot.path), fit: BoxFit.contain),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: WarangButton.secondary(
                  label: 'Back to preview',
                  expand: false,
                  onPressed: () => setState(() => _showFullPhoto = false),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: _MetricsBox(
                  lines: [
                    '${shot.lens} (${shot.orientation}) - '
                        '${shot.width}x${shot.height} - '
                        '${(shot.bytes / 1024).toStringAsFixed(1)} KB - '
                        'EXIF=${shot.exifOrientation}',
                    shot.path,
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (ready)
              Center(child: CameraPreview(controller))
            else
              Center(
                child: Text(
                  _starting
                      ? 'Starting camera (${_lens.name})...'
                      : 'Camera unavailable',
                  style: WarangType.body.copyWith(color: Colors.white),
                ),
              ),
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      WarangButton.secondary(
                        label: 'Close',
                        expand: false,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      WarangButton.secondary(
                        label: _lens == CameraLensDirection.back
                            ? 'Flip (Back)'
                            : 'Flip (Front)',
                        expand: false,
                        onPressed: _flipLens,
                      ),
                      WarangButton.secondary(
                        label: 'Warm restart',
                        expand: false,
                        onPressed: () => _startCamera(isCold: false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _MetricsBox(
                    lines: [
                      'Cold: ${_coldStartMs != null ? "${_coldStartMs}ms" : "-"} | '
                          'Warm: ${_warmStartMs != null ? "${_warmStartMs}ms" : "-"} | '
                          'Shutter: ${_shutterMs != null ? "${_shutterMs}ms" : "-"}',
                      if (shot != null)
                        'Last: ${shot.lens} ${shot.orientation} '
                            '${shot.width}x${shot.height} '
                            '(${(shot.bytes / 1024).toStringAsFixed(1)} KB, EXIF=${shot.exifOrientation})',
                      ..._logLines.take(4),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (shot != null)
                    GestureDetector(
                      onTap: () => setState(() => _showFullPhoto = true),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            WarangRadius.photo,
                          ),
                          child: Image.file(File(shot.path), fit: BoxFit.cover),
                        ),
                      ),
                    )
                  else
                    const SizedBox(width: 64, height: 64),
                  WarangButton.primary(
                    label: _capturing ? 'Shooting...' : 'Take photo',
                    expand: false,
                    onPressed: ready && !_capturing ? _takePhoto : null,
                  ),
                  const SizedBox(width: 64, height: 64),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricsBox extends StatelessWidget {
  const _MetricsBox({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(WarangRadius.chip),
    ),
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final line in lines)
            Text(
              line,
              style: WarangType.caption.copyWith(color: Colors.white),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    ),
  );
}

class _SpikeShot {
  const _SpikeShot({
    required this.path,
    required this.lens,
    required this.orientation,
    required this.bytes,
    required this.width,
    required this.height,
    required this.exifOrientation,
  });

  final String path;
  final String lens;
  final String orientation;
  final int bytes;
  final int width;
  final int height;
  final String exifOrientation;
}

class _JpegMeta {
  const _JpegMeta({
    required this.width,
    required this.height,
    required this.exifOrientation,
  });

  final int width;
  final int height;
  final String exifOrientation;
}

_JpegMeta _inspectJpeg(Uint8List bytes) {
  final decoded = img.decodeJpg(bytes);
  if (decoded == null) {
    return const _JpegMeta(width: 0, height: 0, exifOrientation: 'decode-fail');
  }
  final orientation = decoded.exif.imageIfd.orientation;
  return _JpegMeta(
    width: decoded.width,
    height: decoded.height,
    exifOrientation: orientation?.toString() ?? 'none',
  );
}
