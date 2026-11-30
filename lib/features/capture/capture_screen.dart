import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/camera/capture_camera.dart';
import '../../app/device_providers.dart';
import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';
import '../../core/formatting.dart';
import '../../core/place_categories.dart';
import '../../data/places/place_book.dart';
import '../../data/places/place_book_installer.dart';
import '../places/place_picker_sheet.dart';
import 'camera_permission_card.dart';

enum _LocationState { locating, located, unavailable }

enum _CaptureStage { viewfinder, review }

/// In-app camera viewfinder followed by polaroid review on the same route
/// (FEAT-008). Pops with the saved [Moment], or null when capture is cancelled.
class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen({
    super.key,
    this.initialPhoto,
    this.fetchLocation = true,
  });

  final XFile? initialPhoto;
  final bool fetchLocation;

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _captionController = TextEditingController();
  late final AnimationController _shrink;
  late final DateTime _capturedAt = ref.read(clockProvider)();
  late final CaptureCamera _camera = ref.read(captureCameraProvider);
  StreamSubscription<CaptureCameraStatus>? _cameraStatusSub;

  late _CaptureStage _stage;
  CaptureCameraStatus _cameraStatus = CaptureCameraStatus.starting;
  CameraLens _lens = CameraLens.back;
  CaptureFlash _flash = CaptureFlash.off;
  bool _cameFromViewfinder = false;
  bool _capturing = false;
  String? _ownedTempPath;

  XFile? _photo;
  LocationFix? _position;
  var _location = _LocationState.unavailable;
  BookPlace? _suggestedPlace;
  BookPlace? _acceptedPlace;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _shrink = AnimationController(
      vsync: this,
      duration: WarangMotion.slide.duration,
    );
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialPhoto != null) {
      _photo = widget.initialPhoto;
      _stage = _CaptureStage.review;
    } else {
      _stage = _CaptureStage.viewfinder;
      _cameraStatus = _camera.currentStatus;
      _cameraStatusSub = _camera.status.listen((next) {
        if (!mounted) return;
        setState(() => _cameraStatus = next);
      });
      unawaited(_camera.start(lens: _lens, flash: _flash));
    }
    if (widget.fetchLocation) {
      _location = _LocationState.locating;
      _getPosition();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // R-7 and F5: stop the camera on inactive/paused and restart on resumed
    // only while the viewfinder is active.
    if (_stage != _CaptureStage.viewfinder) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_camera.stop());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_camera.start(lens: _lens, flash: _flash));
    }
  }

  Future<void> _closeViewfinder() async {
    await _camera.stop();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _shoot() async {
    if (_capturing || _cameraStatus != CaptureCameraStatus.ready) return;
    setState(() => _capturing = true);
    final photo = await _camera.takePhoto();
    if (!mounted) return;
    if (photo == null) {
      setState(() => _capturing = false);
      return;
    }
    setState(() {
      _capturing = false;
      _photo = photo;
      _ownedTempPath = photo.path;
      _cameFromViewfinder = true;
      _stage = _CaptureStage.review;
    });
  }

  Future<void> _openFallbackPicker() async {
    await _camera.stop();
    if (!mounted) return;
    final photo = await ref.read(cameraPickerProvider)();
    if (!mounted) return;
    if (photo == null) return;
    setState(() {
      _photo = photo;
      _ownedTempPath = null;
      _cameFromViewfinder = false;
      _stage = _CaptureStage.review;
    });
  }

  Future<void> _retake() async {
    if (_saving) return;
    if (_cameFromViewfinder) {
      await _deleteOwnedTempPhoto();
      if (!mounted) return;
      setState(() {
        _photo = null;
        _stage = _CaptureStage.viewfinder;
        _cameraStatus = CaptureCameraStatus.starting;
      });
      _ensureStatusSubscription();
      unawaited(_camera.start(lens: _lens, flash: _flash));
      return;
    }
    final photo = await ref.read(cameraPickerProvider)();
    if (!mounted || photo == null) return;
    setState(() => _photo = photo);
  }

  void _ensureStatusSubscription() {
    _cameraStatusSub ??= _camera.status.listen((next) {
      if (!mounted) return;
      setState(() => _cameraStatus = next);
    });
  }

  Future<void> _deleteOwnedTempPhoto() async {
    final path = _ownedTempPath;
    _ownedTempPath = null;
    if (path == null) return;
    final file = File(path);
    if (file.existsSync()) {
      try {
        await file.delete();
      } on Object catch (_) {}
    }
  }

  Future<void> _handlePermissionPrimary() async {
    switch (_cameraStatus) {
      case CaptureCameraStatus.denied:
        await _camera.start(
          lens: _lens,
          flash: _flash,
          requestPermission: true,
        );
      case CaptureCameraStatus.permanentlyDenied:
      case CaptureCameraStatus.restricted:
        await _camera.openSettings();
      case CaptureCameraStatus.failed:
      case CaptureCameraStatus.starting:
      case CaptureCameraStatus.ready:
        await _camera.start(lens: _lens, flash: _flash);
    }
  }

  Future<void> _flipLens() async {
    final lenses = _camera.availableLenses;
    if (lenses.length < 2) return;
    final next = _lens == CameraLens.back ? CameraLens.front : CameraLens.back;
    setState(() => _lens = next);
    await _camera.start(lens: next, flash: _flash);
  }

  Future<void> _cycleFlash() async {
    final next = switch (_flash) {
      CaptureFlash.off => CaptureFlash.auto,
      CaptureFlash.auto => CaptureFlash.on,
      CaptureFlash.on => CaptureFlash.off,
    };
    setState(() => _flash = next);
    await _camera.setFlash(next);
  }

  Future<void> _getPosition() async {
    final position = await ref.read(locationReaderProvider)();
    if (!mounted) return;
    setState(() {
      _position = position;
      _location = position == null
          ? _LocationState.unavailable
          : _LocationState.located;
    });
    if (position != null) {
      await _lookupNearby(position);
    }
  }

  Future<void> _lookupNearby(LocationFix position) async {
    final state = ref.read(placeBookProvider);
    final book = state.book;
    if (!state.isReady || book == null) return;
    final radius = (position.accuracyM ?? 50.0).clamp(25.0, 75.0);
    final nearby = await book.nearby(
      LatLng(position.latitude, position.longitude),
      radius,
      limit: 1,
    );
    if (!mounted) return;
    setState(() {
      _suggestedPlace = nearby.isEmpty ? null : nearby.first;
    });
  }

  Future<void> _pickOtherPlace() async {
    final position = _position;
    if (position == null) return;
    final picked = await showPlacePickerSheet(
      context,
      near: LatLng(position.latitude, position.longitude),
      allowUserPlace: false,
      showNearbyWhenEmpty: true,
    );
    if (!mounted || picked is! BookPlacePick) return;
    WarangHaptic.selection.play();
    setState(() {
      _suggestedPlace = picked.place;
      _acceptedPlace = picked.place;
    });
  }

  Future<void> _save() async {
    final photo = _photo;
    if (photo == null || _saving) return;
    setState(() => _saving = true);
    try {
      final caption = _captionController.text.trim();
      final moment = await ref
          .read(repositoryProvider)
          .captureMoment(
            photo: File(photo.path),
            caption: caption.isEmpty ? null : caption,
            latitude: _position?.latitude,
            longitude: _position?.longitude,
            accuracyM: _position?.accuracyM,
            place: _acceptedPlace,
            capturedAt: _capturedAt,
          );
      if (!mounted) return;
      // The moment is already written; delete any temp shot file and shrink
      // the photo into its pin (S3).
      unawaited(_deleteOwnedTempPhoto());
      WarangHaptic.medium.play();
      if (!WarangMotion.reduced(context)) {
        await _shrink.animateTo(1, curve: Curves.easeInCubic);
      }
      if (mounted) Navigator.of(context).pop(moment);
    } on Exception catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showWarangSnackBar(
        context,
        "Couldn't save this photo. It's still here - try again.",
        aboveNavigation: false,
        duration: const Duration(seconds: 8),
        action: SnackBarAction(label: 'Retry', onPressed: _save),
      );
    }
  }

  /// The place stamp: where (or the locating state), then the time.
  List<String> get _placeLines {
    final time = formatTime(_capturedAt);
    final position = _position;
    return switch (_location) {
      _LocationState.locating => ['Locating…', time],
      _LocationState.located => [
        ...formatCoordinates(
          position!.latitude,
          position.longitude,
        ).split(' · '),
        time,
      ],
      _LocationState.unavailable => ['No location yet', time],
    };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_cameraStatusSub?.cancel());
    if (_stage == _CaptureStage.viewfinder) {
      unawaited(_camera.stop());
    }
    _shrink.dispose();
    _captionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PlaceBookState>(placeBookProvider, (previous, next) {
      if (previous?.status != PlaceBookStatus.ready &&
          next.isReady &&
          _position != null &&
          _suggestedPlace == null) {
        _lookupNearby(_position!);
      }
    });

    if (_stage == _CaptureStage.viewfinder) {
      return _buildViewfinderScaffold(context);
    }
    return _buildReviewScaffold(context);
  }

  Widget _buildViewfinderScaffold(BuildContext context) {
    final showCard =
        _cameraStatus == CaptureCameraStatus.denied ||
        _cameraStatus == CaptureCameraStatus.permanentlyDenied ||
        _cameraStatus == CaptureCameraStatus.restricted ||
        _cameraStatus == CaptureCameraStatus.failed;
    final flashLabel = switch (_flash) {
      CaptureFlash.off => 'Flash off',
      CaptureFlash.auto => 'Flash auto',
      CaptureFlash.on => 'Flash on',
    };
    final flipLabel = _lens == CameraLens.back
        ? 'Switch to front camera'
        : 'Switch to back camera';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          unawaited(_closeViewfinder());
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_cameraStatus == CaptureCameraStatus.ready)
                  _camera.preview
                else
                  const ColoredBox(color: Colors.black),
                Positioned(
                  top: 12,
                  left: 16,
                  right: 16,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _ClayPill(
                        semanticLabel: 'Close camera',
                        icon: WarangGlyphs.close,
                        label: 'Close',
                        onPressed: _closeViewfinder,
                      ),
                      if (!showCard)
                        _ClayPill(
                          semanticLabel: flashLabel,
                          icon: WarangGlyphs.theme,
                          label: flashLabel,
                          onPressed: _cycleFlash,
                        ),
                    ],
                  ),
                ),
                if (showCard)
                  CameraPermissionCard(
                    status: _cameraStatus,
                    hasRequestedPermission: _camera.hasRequestedPermission,
                    onPrimary: _handlePermissionPrimary,
                    onFallback: _openFallbackPicker,
                  )
                else
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 24,
                    child: Row(
                      children: [
                        const Expanded(child: SizedBox.shrink()),
                        ClayPressable(
                          onPressed:
                              _cameraStatus == CaptureCameraStatus.ready &&
                                  !_capturing
                              ? _shoot
                              : null,
                          haptic: WarangHaptic.light,
                          semanticLabel: 'Take photo',
                          builder: (context, press) => ClaySurface(
                            depth: ClayDepth.clay3,
                            press: press,
                            circle: true,
                            padding: const EdgeInsets.all(4),
                            child: ClaySurface(
                              depth: ClayDepth.clay1,
                              press: press,
                              tone: WarangKeepsake.amber,
                              circle: true,
                              child: const SizedBox.square(dimension: 76),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _camera.availableLenses.length > 1
                                ? _ClayPill(
                                    semanticLabel: flipLabel,
                                    icon: WarangGlyphs.refresh,
                                    label: 'Flip',
                                    onPressed: _flipLens,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReviewScaffold(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final neutrals = WarangNeutrals.of(context);
    final topPadding = MediaQuery.paddingOf(context).top;
    final safeTop = math.max(topPadding, 12.0) + 8.0;
    final screenSize = MediaQuery.sizeOf(context);
    final photoHeight = (screenSize.height * 0.45).clamp(220.0, 480.0);
    final photoCacheWidth =
        (screenSize.width * MediaQuery.devicePixelRatioOf(context)).round();
    final trip = ref.watch(repositoryProvider).tripForCapture(_capturedAt);
    final photoArea = ColoredBox(
      color:
          theme.extension<MapPalette>()?.landAlt ??
          theme.colorScheme.surfaceContainerHighest,
      child: _photo == null
          ? null
          : Image.file(
              File(_photo!.path),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              cacheWidth: photoCacheWidth > 0 ? photoCacheWidth : null,
              errorBuilder: (context, _, _) =>
                  const Center(child: WarangIcon(WarangGlyphs.photo, size: 36)),
            ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: PopScope(
        canPop: !_saving && !_cameFromViewfinder,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || _saving) return;
          if (_cameFromViewfinder) {
            unawaited(_retake());
          }
        },
        child: Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: photoHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // After saving, the photo shrinks into the round pin it
                      // becomes on the map. Nothing is drawn over the photo.
                      AnimatedBuilder(
                        animation: _shrink,
                        child: photoArea,
                        builder: (context, child) {
                          final t = _shrink.value;
                          if (t == 0) return child!;
                          final side = math.min(
                            MediaQuery.sizeOf(context).width,
                            photoHeight,
                          );
                          return Center(
                            child: Transform.scale(
                              scale: 1 - .8 * t,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  side / 2 * t,
                                ),
                                child: SizedBox(
                                  width: lerpDouble(
                                    MediaQuery.sizeOf(context).width,
                                    side,
                                    t,
                                  ),
                                  height: lerpDouble(photoHeight, side, t),
                                  child: child,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      Positioned(
                        top: safeTop,
                        left: 16,
                        right: 16,
                        // Wraps rather than overlaps at large text sizes.
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _ClayPill(
                              semanticLabel: 'Retake photograph',
                              icon: WarangGlyphs.refresh,
                              label: 'Retake',
                              onPressed: _saving ? null : _retake,
                            ),
                            _ClayPill(
                              semanticLabel: 'Cancel capture',
                              icon: WarangGlyphs.close,
                              label: 'Close',
                              onPressed: _saving
                                  ? null
                                  : () {
                                      unawaited(_deleteOwnedTempPhoto());
                                      Navigator.of(context).pop();
                                    },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Wraps at large text sizes, so the chip keeps its words.
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 16,
                        runSpacing: 12,
                        children: [
                          // Room for three lines from the start, so nothing
                          // below moves when the location arrives.
                          SizedBox(
                            width: 120,
                            height: 80,
                            child: Center(
                              child: Semantics(
                                liveRegion: true,
                                child: WarangStamp.place(
                                  id: 'capture-${_capturedAt.microsecondsSinceEpoch}',
                                  lines: _placeLines,
                                  tone: WarangKeepsake.dagat,
                                ),
                              ),
                            ),
                          ),
                          WarangChip(
                            label: 'Saving to ${trip.title}',
                            tone: WarangKeepsake.forTrip(trip),
                            icon: WarangGlyphs.trips,
                          ),
                        ],
                      ),
                      if (_suggestedPlace != null) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            WarangChip(
                              label: 'At ${_suggestedPlace!.name}?',
                              tone: PlaceCategories.byKey(
                                _suggestedPlace!.category,
                              )?.tone,
                              icon: PlaceCategories.byKey(
                                _suggestedPlace!.category,
                              )?.glyph,
                              selected: _acceptedPlace == _suggestedPlace,
                              onSelected: () {
                                WarangHaptic.selection.play();
                                setState(() {
                                  _acceptedPlace =
                                      _acceptedPlace == _suggestedPlace
                                      ? null
                                      : _suggestedPlace;
                                });
                              },
                            ),
                            TextButton(
                              onPressed: _saving ? null : _pickOtherPlace,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              child: Text(
                                'Other place',
                                style: WarangType.meta.copyWith(
                                  color: neutrals.inkSoft,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      WarangField(
                        label: 'Caption',
                        controller: _captionController,
                        multiline: true,
                        minLines: 3,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.done,
                        hintText: 'Say something (optional)',
                        // The caption is written on the polaroid, by hand.
                        style: WarangType.handL.copyWith(color: neutrals.ink),
                        hintStyle: WarangType.handL.copyWith(
                          color: neutrals.inkFaint,
                        ),
                      ),
                      const SizedBox(height: 18),
                      WarangButton.primary(
                        label: _saving ? 'Saving...' : 'Save',
                        onPressed: _saving ? null : _save,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Save now, caption later. One tap is enough.',
                        textAlign: TextAlign.center,
                        style: WarangType.meta.copyWith(
                          color: neutrals.inkFaint,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A `surface` clay pill, with an icon and a label (S3), for controls that
/// sit on the photo.
class _ClayPill extends StatelessWidget {
  const _ClayPill({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.semanticLabel,
  });

  final WarangGlyph icon;
  final String label;
  final VoidCallback? onPressed;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => ClayPressable(
    onPressed: onPressed,
    semanticLabel: semanticLabel,
    builder: (context, press) => ClaySurface(
      depth: ClayDepth.clay2,
      press: press,
      borderRadius: BorderRadius.circular(WarangRadius.pill),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Center(
            widthFactor: 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                WarangIcon(icon, size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: ExcludeSemantics(
                    child: Text(
                      label,
                      style: WarangType.button.copyWith(
                        color: WarangNeutrals.of(context).ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
