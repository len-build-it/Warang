import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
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
import '../../core/place_categories.dart';
import '../../core/snap_crop.dart';
import '../../data/files/photo_store.dart';
import '../../data/places/place_book.dart';
import '../../data/places/place_book_installer.dart';
import '../places/place_picker_sheet.dart';
import 'viewfinder.dart';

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

  /// Key for the 1:1 reframe gesture surface on the review card.
  static const reframeSurfaceKey = Key('capture_reframe_surface');

  final XFile? initialPhoto;
  final bool fetchLocation;

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final _captionController = TextEditingController();
  late final AnimationController _shrink;
  late final AnimationController _develop;
  late final DateTime _capturedAt = ref.read(clockProvider)();
  late final CaptureCamera _camera = ref.read(captureCameraProvider);
  StreamSubscription<CaptureCameraStatus>? _cameraStatusSub;

  late _CaptureStage _stage;
  CaptureCameraStatus _cameraStatus = CaptureCameraStatus.starting;
  CameraLens _lens = CameraLens.back;
  CaptureFlash _flash = CaptureFlash.off;
  double _zoom = 1.0;
  bool _cameFromViewfinder = false;
  bool _capturing = false;
  bool _retaking = false;
  String? _ownedTempPath;

  XFile? _photo;
  ({int width, int height})? _photoSize;
  double _cropOffset = 0.0;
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
    _develop = AnimationController(
      vsync: this,
      duration: WarangMotion.slide.duration,
      value: widget.initialPhoto != null ? 1.0 : 0.0,
    );
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialPhoto != null) {
      _photo = widget.initialPhoto;
      _photoSize = PhotoStore.readOrientedSizeSync(
        File(widget.initialPhoto!.path),
      );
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
    XFile? photo;
    try {
      photo = await _camera.takePhoto();
    } on Exception catch (_) {
      photo = null;
    }
    if (!mounted) return;
    if (photo == null) {
      setState(() => _capturing = false);
      showWarangSnackBar(
        context,
        "Couldn't take photo. Try again.",
        aboveNavigation: false,
        duration: const Duration(seconds: 4),
      );
      return;
    }
    final captured = photo;
    final reduced = WarangMotion.reduced(context);
    _develop.value = reduced ? 1.0 : 0.0;
    setState(() {
      _capturing = false;
      _photo = captured;
      _photoSize = PhotoStore.readOrientedSizeSync(File(captured.path));
      _cropOffset = 0.0;
      _ownedTempPath = captured.path;
      _cameFromViewfinder = true;
      _stage = _CaptureStage.review;
    });
    if (!reduced) {
      unawaited(_develop.animateTo(1.0, curve: WarangMotion.slide.settleCurve));
    }
  }

  Future<void> _openFallbackPicker() async {
    await _camera.stop();
    if (!mounted) return;
    final photo = await ref.read(cameraPickerProvider)();
    if (!mounted) return;
    if (photo == null) return;
    _develop.value = 1.0;
    setState(() {
      _photo = photo;
      _photoSize = PhotoStore.readOrientedSizeSync(File(photo.path));
      _cropOffset = 0.0;
      _ownedTempPath = null;
      _cameFromViewfinder = false;
      _stage = _CaptureStage.review;
    });
  }

  Future<void> _retake() async {
    if (_saving || _retaking) return;
    if (_cameFromViewfinder) {
      _retaking = true;
      if (!WarangMotion.reduced(context)) {
        await _develop.animateTo(0.0, curve: WarangMotion.slide.settleCurve);
        if (!mounted) return;
      } else {
        _develop.value = 0.0;
      }
      _deleteOwnedTempPhoto();
      if (!mounted) return;
      setState(() {
        _retaking = false;
        _photo = null;
        _photoSize = null;
        _cropOffset = 0.0;
        _zoom = 1.0;
        _stage = _CaptureStage.viewfinder;
        _cameraStatus = CaptureCameraStatus.starting;
      });
      _ensureStatusSubscription();
      unawaited(_camera.start(lens: _lens, flash: _flash));
      return;
    }
    final photo = await ref.read(cameraPickerProvider)();
    if (!mounted || photo == null) return;
    setState(() {
      _photo = photo;
      _photoSize = PhotoStore.readOrientedSizeSync(File(photo.path));
      _cropOffset = 0.0;
    });
  }

  void _onReframeDrag(double deltaPx, double viewportSide) {
    final size = _photoSize;
    if (size == null || _saving) return;
    final next = applyReframeDrag(
      currentOffset: _cropOffset,
      deltaPx: deltaPx,
      viewportSide: viewportSide,
      width: size.width,
      height: size.height,
    );
    if (next != _cropOffset) {
      setState(() => _cropOffset = next);
    }
  }

  void _ensureStatusSubscription() {
    _cameraStatusSub ??= _camera.status.listen((next) {
      if (!mounted) return;
      setState(() => _cameraStatus = next);
    });
  }

  void _deleteOwnedTempPhoto() {
    final path = _ownedTempPath;
    _ownedTempPath = null;
    if (path == null) return;
    final file = File(path);
    if (file.existsSync()) {
      try {
        file.deleteSync();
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
    setState(() {
      _lens = next;
      _zoom = 1.0;
    });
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

  Future<void> _setZoom(double zoom) async {
    final clamped = zoom.clamp(_camera.minZoom, _camera.maxZoom);
    setState(() => _zoom = clamped);
    await _camera.setZoom(clamped);
  }

  Future<void> _setFocusPoint(Offset point) async {
    await _camera.setFocusPoint(point);
  }

  Future<void> _getPosition() async {
    LocationFix? position;
    try {
      position = await ref.read(locationReaderProvider)();
    } on TimeoutException {
      // A capture goes on without a location.
    }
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
    final List<BookPlace> nearby;
    try {
      nearby = await book.nearby(
        LatLng(position.latitude, position.longitude),
        radius,
        limit: 1,
      );
    } on Exception catch (e) {
      // The suggestion is optional; the capture goes on without it.
      if (kDebugMode) debugPrint('CaptureScreen nearby lookup failed: $e');
      return;
    }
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
            cropOffset: _cropOffset,
            capturedAt: _capturedAt,
          );
      if (!mounted) return;
      // The moment is already written; delete any temp shot file and shrink
      // the photo into its pin (S3).
      _deleteOwnedTempPhoto();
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

  /// The town at the photo's position, once the place book has it.
  String? get _town {
    final position = _position;
    return position == null
        ? null
        : ref
              .watch(townProvider((position.latitude, position.longitude)))
              .value;
  }

  String _placeStatus(String? town) => switch (_location) {
    _LocationState.locating => 'Locating…',
    _LocationState.located => town ?? 'Location added',
    _LocationState.unavailable => 'No location yet',
  };

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_cameraStatusSub?.cancel());
    if (_stage == _CaptureStage.viewfinder) {
      unawaited(_camera.stop());
    }
    _develop.dispose();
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

  Widget _buildViewfinderScaffold(BuildContext context) =>
      AnnotatedRegion<SystemUiOverlayStyle>(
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
            body: Viewfinder(
              camera: _camera,
              status: _cameraStatus,
              lens: _lens,
              flash: _flash,
              zoom: _zoom,
              capturing: _capturing,
              onClose: _closeViewfinder,
              onShoot: _shoot,
              onFlip: _flipLens,
              onCycleFlash: _cycleFlash,
              onZoomChanged: _setZoom,
              onFocusTap: _setFocusPoint,
              onPermissionPrimary: _handlePermissionPrimary,
              onFallback: _openFallbackPicker,
            ),
          ),
        ),
      );

  Widget _buildReviewScaffold(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final neutrals = WarangNeutrals.of(context);
    final screenSize = MediaQuery.sizeOf(context);
    final maxSideFromHeight = (screenSize.height - 420.0).clamp(160.0, 340.0);
    final frameMaxWidth = math.min(screenSize.width - 40.0, maxSideFromHeight);
    final photoCacheWidth =
        (frameMaxWidth * MediaQuery.devicePixelRatioOf(context)).round();
    final trip = ref.watch(repositoryProvider).tripForCapture(_capturedAt);
    final photoSize = _photoSize;
    final photoWidth = photoSize?.width ?? 0;
    final photoHeight = photoSize?.height ?? 0;
    final reframable = canReframe(width: photoWidth, height: photoHeight);
    final portrait = isPortraitPhoto(width: photoWidth, height: photoHeight);
    final alignment = snapAlignment(
      width: photoWidth,
      height: photoHeight,
      cropOffset: _cropOffset,
    );

    final town = _town;
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.4;

    final photoArea = LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth;
        final content = ColoredBox(
          color:
              theme.extension<MapPalette>()?.landAlt ??
              theme.colorScheme.surfaceContainerHighest,
          child: _photo == null
              ? null
              : Image.file(
                  File(_photo!.path),
                  fit: BoxFit.cover,
                  alignment: alignment,
                  width: double.infinity,
                  height: double.infinity,
                  cacheWidth: photoCacheWidth > 0 ? photoCacheWidth : null,
                  errorBuilder: (_, _, _) => const AlbumSpot(),
                ),
        );
        return GestureDetector(
          key: CaptureScreen.reframeSurfaceKey,
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: reframable && portrait && !_saving
              ? (details) => _onReframeDrag(details.delta.dy, side)
              : null,
          onHorizontalDragUpdate: reframable && !portrait && !_saving
              ? (details) => _onReframeDrag(details.delta.dx, side)
              : null,
          child: content,
        );
      },
    );

    final framedSnap = WarangPolaroid(
      photoAspectRatio: 1,
      frame: const EdgeInsets.fromLTRB(10, 10, 10, 18),
      photo: photoArea,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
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
          body: SafeArea(
            // Save stays in view, above the keyboard too.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                          // Wraps rather than overlaps at large text sizes.
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ViewfinderPill(
                                semanticLabel: 'Retake photograph',
                                icon: WarangGlyphs.refresh,
                                label: 'Retake',
                                onPressed: _saving ? null : _retake,
                              ),
                              ViewfinderPill(
                                semanticLabel: 'Cancel capture',
                                icon: WarangGlyphs.close,
                                label: 'Close',
                                onPressed: _saving
                                    ? null
                                    : () {
                                        _deleteOwnedTempPhoto();
                                        Navigator.of(context).pop();
                                      },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: math.max(frameMaxWidth, 160.0),
                              ),
                              child: RepaintBoundary(
                                child: AnimatedBuilder(
                                  animation: _develop,
                                  builder: (context, child) {
                                    final d = _develop.value.clamp(0.0, 1.0);
                                    final reduced = WarangMotion.reduced(
                                      context,
                                    );
                                    final scale = reduced || d == 1.0
                                        ? 1.0
                                        : lerpDouble(1.06, 1.0, d)!;
                                    final tilt = reduced || d == 1.0
                                        ? 0.0
                                        : -0.025 * math.sin(d * math.pi);
                                    return Transform.rotate(
                                      angle: tilt,
                                      child: Transform.scale(
                                        scale: scale,
                                        child: child,
                                      ),
                                    );
                                  },
                                  // After saving, the snap shrinks into the round
                                  // pin it becomes on the map.
                                  child: AnimatedBuilder(
                                    animation: _shrink,
                                    child: framedSnap,
                                    builder: (context, child) {
                                      final t = _shrink.value;
                                      if (t == 0) return child!;
                                      return Transform.scale(
                                        scale: 1 - .8 * t,
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            frameMaxWidth / 2 * t,
                                          ),
                                          child: child,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (reframable) ...[
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              'Drag the photo to adjust it',
                              textAlign: TextAlign.center,
                              style: WarangType.meta.copyWith(
                                color: neutrals.inkFaint,
                              ),
                            ),
                          ),
                        ],
                        RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: _develop,
                            builder: (context, child) {
                              final d = _develop.value.clamp(0.0, 1.0);
                              if (d == 1.0 || WarangMotion.reduced(context)) {
                                return child!;
                              }
                              return Opacity(
                                opacity: d,
                                child: Transform.translate(
                                  offset: Offset(0, 28 * (1 - d)),
                                  child: child,
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                12,
                                24,
                                16,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Side by side, or stacked when large text needs
                                  // the full width for the chip's words.
                                  Flex(
                                    direction: largeText
                                        ? Axis.vertical
                                        : Axis.horizontal,
                                    crossAxisAlignment: largeText
                                        ? CrossAxisAlignment.start
                                        : CrossAxisAlignment.center,
                                    children: [
                                      // Redrawn, not replaced, when the town
                                      // arrives, so nothing below moves.
                                      WarangPostmark(
                                        id: 'capture-${_capturedAt.microsecondsSinceEpoch}',
                                        date: _capturedAt,
                                        town: town,
                                        ink: WarangKeepsake.dagat.text(
                                          theme.brightness,
                                        ),
                                      ),
                                      const SizedBox(width: 14, height: 8),
                                      Flexible(
                                        // The scroll view has no height to share.
                                        flex: largeText ? 0 : 1,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Semantics(
                                              liveRegion: true,
                                              child: Text(
                                                _placeStatus(town),
                                                style: WarangType.meta.copyWith(
                                                  color: neutrals.inkSoft,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            WarangChip(
                                              label: 'Saving to ${trip.title}',
                                              tone: WarangKeepsake.forTrip(
                                                trip,
                                              ),
                                              icon: WarangGlyphs.trips,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_suggestedPlace != null) ...[
                                    const SizedBox(height: 12),
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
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
                                          selected:
                                              _acceptedPlace == _suggestedPlace,
                                          onSelected: () {
                                            WarangHaptic.selection.play();
                                            setState(() {
                                              _acceptedPlace =
                                                  _acceptedPlace ==
                                                      _suggestedPlace
                                                  ? null
                                                  : _suggestedPlace;
                                            });
                                          },
                                        ),
                                        TextButton(
                                          onPressed: _saving
                                              ? null
                                              : _pickOtherPlace,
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
                                  const SizedBox(height: 12),
                                  WarangField(
                                    label: 'Caption',
                                    controller: _captionController,
                                    multiline: true,
                                    minLines: 3,
                                    maxLines: 5,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    textInputAction: TextInputAction.done,
                                    hintText: 'Say something (optional)',
                                    // The caption is written on the print, by hand.
                                    style: WarangType.handL.copyWith(
                                      color: neutrals.ink,
                                    ),
                                    hintStyle: WarangType.handL.copyWith(
                                      color: neutrals.inkFaint,
                                    ),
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
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: WarangButton.primary(
                    label: _saving ? 'Saving...' : 'Save',
                    onPressed: _saving ? null : _save,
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
