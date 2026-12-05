import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../app/camera/capture_camera.dart';
import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';
import 'camera_permission_card.dart';

/// Full-screen Warang snap viewfinder (FEAT-008 + FEAT-009 Part A).
///
/// Renders a fit-to-short-side camera preview behind a centred 1:1 square
/// window over a black backdrop in both themes, dimming the out-of-square
/// bands where FEAT-003 clay controls sit, with zoom chips, pinch-to-zoom,
/// tap-to-focus mapped to the preview rect, a breathing lens-cap shimmer while
/// starting, and landscape adaptation away from the notch.
class Viewfinder extends StatefulWidget {
  const Viewfinder({
    super.key,
    required this.camera,
    required this.status,
    required this.lens,
    required this.flash,
    required this.zoom,
    required this.capturing,
    required this.onClose,
    required this.onShoot,
    required this.onFlip,
    required this.onCycleFlash,
    required this.onZoomChanged,
    required this.onFocusTap,
    required this.onPermissionPrimary,
    required this.onFallback,
  });

  /// Key for the 1:1 square crop window overlay, exposed for geometry tests.
  static const squareWindowKey = Key('viewfinder_square_window');

  /// Computes the centred 1:1 square window rect and fitted preview rect inside
  /// [viewport] for a sensor landscape aspect ratio [sensorAspectRatio]
  /// (`width / height`, `> 1`).
  static ({Rect squareRect, Rect previewRect}) computeLayout({
    required Size viewport,
    required double? sensorAspectRatio,
  }) {
    final side = math.min(viewport.width, viewport.height);
    final center = viewport.center(Offset.zero);
    final squareRect = Rect.fromCenter(
      center: center,
      width: side,
      height: side,
    );
    final ratio = sensorAspectRatio;
    if (ratio == null || !ratio.isFinite || ratio <= 0) {
      return (squareRect: squareRect, previewRect: squareRect);
    }
    final landscape = viewport.width > viewport.height;
    final previewWidth = landscape ? side * ratio : side;
    final previewHeight = landscape ? side : side * ratio;
    final previewRect = Rect.fromCenter(
      center: center,
      width: previewWidth,
      height: previewHeight,
    );
    return (squareRect: squareRect, previewRect: previewRect);
  }

  final CaptureCamera camera;
  final CaptureCameraStatus status;
  final CameraLens lens;
  final CaptureFlash flash;
  final double zoom;
  final bool capturing;
  final VoidCallback onClose;
  final VoidCallback onShoot;
  final VoidCallback onFlip;
  final VoidCallback onCycleFlash;
  final ValueChanged<double> onZoomChanged;
  final ValueChanged<Offset> onFocusTap;
  final VoidCallback onPermissionPrimary;
  final VoidCallback onFallback;

  @override
  State<Viewfinder> createState() => _ViewfinderState();
}

class _ViewfinderState extends State<Viewfinder> with TickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final AnimationController _focusPop = AnimationController(
    vsync: this,
    duration: WarangMotion.pop.duration,
  );
  late final AnimationController _shutterFlash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 140),
  );

  Timer? _focusHideTimer;
  Offset? _focusPosition;
  double _focusOpacity = 0;
  double _pinchBaseZoom = 1.0;

  bool get _showsCard =>
      widget.status == CaptureCameraStatus.denied ||
      widget.status == CaptureCameraStatus.permanentlyDenied ||
      widget.status == CaptureCameraStatus.restricted ||
      widget.status == CaptureCameraStatus.failed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncShimmer();
  }

  @override
  void didUpdateWidget(covariant Viewfinder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
      _syncShimmer();
    }
    if (!oldWidget.capturing && widget.capturing) {
      _triggerShutterFlash();
    }
  }

  void _syncShimmer() {
    final reduced = WarangMotion.reduced(context);
    final shouldPulse =
        widget.status == CaptureCameraStatus.starting && !reduced;
    if (shouldPulse) {
      if (!_shimmer.isAnimating) {
        _shimmer.repeat(reverse: true);
      }
    } else {
      if (_shimmer.isAnimating) _shimmer.stop();
      _shimmer.value = 0.5;
    }
  }

  void _triggerShutterFlash() {
    if (WarangMotion.reduced(context)) return;
    _shutterFlash.forward(from: 0);
  }

  void _handleFocusTap(TapUpDetails details, Rect previewRect) {
    if (widget.status != CaptureCameraStatus.ready ||
        previewRect.width <= 0 ||
        previewRect.height <= 0) {
      return;
    }
    final local = details.localPosition;
    final normalized = Offset(
      ((local.dx - previewRect.left) / previewRect.width).clamp(0.0, 1.0),
      ((local.dy - previewRect.top) / previewRect.height).clamp(0.0, 1.0),
    );
    widget.onFocusTap(normalized);

    _focusHideTimer?.cancel();
    setState(() {
      _focusPosition = local;
      _focusOpacity = 1;
    });
    if (WarangMotion.reduced(context)) {
      _focusPop.value = 1;
    } else {
      _focusPop.forward(from: 0);
    }
    _focusHideTimer = Timer(const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() => _focusOpacity = 0);
    });
  }

  List<double> _zoomPresets() {
    final min = widget.camera.minZoom;
    final max = widget.camera.maxZoom;
    final presets = <double>[];
    if (min <= 0.6) presets.add(0.5);
    presets.add(1.0);
    if (max >= 2.0) presets.add(2.0);
    return presets;
  }

  String _zoomLabel(double value) {
    if ((value - 0.5).abs() < 0.05) return '.5x';
    if ((value - value.roundToDouble()).abs() < 0.05) {
      return '${value.round()}x';
    }
    return '${value.toStringAsFixed(1)}x';
  }

  @override
  void dispose() {
    _focusHideTimer?.cancel();
    _shimmer.dispose();
    _focusPop.dispose();
    _shutterFlash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = WarangMotion.reduced(context);
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final landscape = size.width > size.height;
    // Place landscape controls opposite the larger horizontal safe inset
    // (the notch side); default to the right edge when symmetric.
    final controlsOnLeft = landscape && padding.right > padding.left;

    final previewLayer = LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        final layout = Viewfinder.computeLayout(
          viewport: viewport,
          sensorAspectRatio: widget.camera.previewAspectRatio,
        );
        final squareRect = layout.squareRect;
        final previewRect = layout.previewRect;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _handleFocusTap(details, previewRect),
          onScaleStart: (_) => _pinchBaseZoom = widget.zoom,
          onScaleUpdate: (details) {
            if (widget.status != CaptureCameraStatus.ready) return;
            if (details.pointerCount < 2 &&
                (details.scale - 1.0).abs() < 0.01) {
              return;
            }
            final next = (_pinchBaseZoom * details.scale).clamp(
              widget.camera.minZoom,
              widget.camera.maxZoom,
            );
            widget.onZoomChanged(next);
          },
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Colors.black),
                Positioned.fromRect(
                  rect: previewRect,
                  child: AnimatedOpacity(
                    opacity: widget.status == CaptureCameraStatus.ready ? 1 : 0,
                    duration: WarangMotion.fade,
                    curve: Curves.linear,
                    child: widget.status == CaptureCameraStatus.ready
                        ? SizedBox.expand(child: widget.camera.preview)
                        : const SizedBox.shrink(),
                  ),
                ),
                if (!_showsCard)
                  IgnorePointer(
                    child: CustomPaint(
                      size: viewport,
                      painter: _SquareWindowMaskPainter(squareRect: squareRect),
                    ),
                  ),
                if (!_showsCard)
                  Positioned.fromRect(
                    rect: squareRect,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        key: Viewfinder.squareWindowKey,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.45),
                            width: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (widget.status == CaptureCameraStatus.starting)
                  _LensCapShimmer(animation: _shimmer, reduced: reduced),
                if (_focusPosition != null)
                  Positioned(
                    left: _focusPosition!.dx - 32,
                    top: _focusPosition!.dy - 32,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _focusOpacity,
                        duration: WarangMotion.fade,
                        child: AnimatedBuilder(
                          animation: _focusPop,
                          builder: (context, child) {
                            final scale = reduced
                                ? 1.0
                                : 0.72 +
                                      0.28 *
                                          WarangMotion.pop.curve.transform(
                                            _focusPop.value,
                                          );
                            return Transform.scale(scale: scale, child: child);
                          },
                          child: const _FocusRing(),
                        ),
                      ),
                    ),
                  ),
                // Quick white flash over the square viewfinder window only
                // (disabled under reduced motion).
                Positioned.fromRect(
                  rect: squareRect,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _shutterFlash,
                      builder: (context, _) {
                        if (reduced || !_shutterFlash.isAnimating) {
                          return const SizedBox.shrink();
                        }
                        final alpha = (1.0 - _shutterFlash.value).clamp(
                          0.0,
                          1.0,
                        );
                        return ColoredBox(
                          color: Colors.white.withValues(alpha: alpha * 0.85),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    return ColoredBox(
      color: Colors.black,
      child: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            previewLayer,
            if (!_showsCard && !landscape) ..._portraitScrims(),
            if (!_showsCard && landscape) _landscapeScrim(controlsOnLeft),
            if (_showsCard) ...[
              Positioned(
                top: 12,
                left: 16,
                child: Semantics(
                  sortKey: const OrdinalSortKey(1),
                  child: ViewfinderPill(
                    icon: WarangGlyphs.close,
                    label: 'Close',
                    semanticLabel: 'Close camera',
                    onPressed: widget.onClose,
                  ),
                ),
              ),
              CameraPermissionCard(
                status: widget.status,
                hasRequestedPermission: widget.camera.hasRequestedPermission,
                onPrimary: widget.onPermissionPrimary,
                onFallback: widget.onFallback,
              ),
            ] else if (landscape)
              _buildLandscapeControls(context, controlsOnLeft: controlsOnLeft)
            else
              _buildPortraitControls(context),
          ],
        ),
      ),
    );
  }

  List<Widget> _portraitScrims() => [
    Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: 104,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.20),
                Colors.black.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    ),
    Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      height: 196,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                Colors.black.withValues(alpha: 0.30),
                Colors.black.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    ),
  ];

  Widget _landscapeScrim(bool controlsOnLeft) => Positioned(
    top: 0,
    bottom: 0,
    left: controlsOnLeft ? 0 : null,
    right: controlsOnLeft ? null : 0,
    width: 176,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: controlsOnLeft
                ? Alignment.centerLeft
                : Alignment.centerRight,
            end: controlsOnLeft ? Alignment.centerRight : Alignment.centerLeft,
            colors: [
              Colors.black.withValues(alpha: 0.30),
              Colors.black.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    ),
  );

  WarangGlyph get _flashIcon => widget.flash == CaptureFlash.off
      ? WarangGlyphs.flashOff
      : WarangGlyphs.flash;

  String get _flashShortLabel => switch (widget.flash) {
    CaptureFlash.off => 'Off',
    CaptureFlash.auto => 'Auto',
    CaptureFlash.on => 'On',
  };

  String get _flashSemanticLabel => switch (widget.flash) {
    CaptureFlash.off => 'Flash off',
    CaptureFlash.auto => 'Flash auto',
    CaptureFlash.on => 'Flash on',
  };

  String get _flipSemanticLabel => widget.lens == CameraLens.back
      ? 'Switch to front camera'
      : 'Switch to back camera';

  Widget _buildPortraitControls(BuildContext context) {
    final presets = _zoomPresets();
    final canFlip = widget.camera.availableLenses.length > 1;
    final shutterReady =
        widget.status == CaptureCameraStatus.ready && !widget.capturing;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Semantics(
                  sortKey: const OrdinalSortKey(1),
                  child: ViewfinderPill(
                    icon: WarangGlyphs.close,
                    label: 'Close',
                    semanticLabel: 'Close camera',
                    onPressed: widget.onClose,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Semantics(
                  sortKey: const OrdinalSortKey(2),
                  child: ViewfinderPill(
                    icon: _flashIcon,
                    label: _flashShortLabel,
                    semanticLabel: _flashSemanticLabel,
                    selected: widget.flash != CaptureFlash.off,
                    onPressed: widget.onCycleFlash,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (presets.length > 1) ...[
                Semantics(
                  sortKey: const OrdinalSortKey(3),
                  child: _ZoomStrip(
                    presets: presets,
                    currentZoom: widget.zoom,
                    labelFor: _zoomLabel,
                    onSelected: (value) {
                      WarangHaptic.selection.play();
                      widget.onZoomChanged(value);
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  // Balanced blank slot keeps the shutter centred (reserved
                  // for C-3 if gallery import is ever added).
                  const Expanded(child: SizedBox.shrink()),
                  Semantics(
                    sortKey: const OrdinalSortKey(4),
                    child: _ShutterButton(
                      onPressed: shutterReady ? widget.onShoot : null,
                    ),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: canFlip
                          ? Semantics(
                              sortKey: const OrdinalSortKey(5),
                              child: ViewfinderPill(
                                icon: WarangGlyphs.refresh,
                                label: 'Flip',
                                semanticLabel: _flipSemanticLabel,
                                compact: true,
                                onPressed: widget.onFlip,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLandscapeControls(
    BuildContext context, {
    required bool controlsOnLeft,
  }) {
    final presets = _zoomPresets();
    final canFlip = widget.camera.availableLenses.length > 1;
    final shutterReady =
        widget.status == CaptureCameraStatus.ready && !widget.capturing;

    final closePill = Semantics(
      sortKey: const OrdinalSortKey(1),
      child: ViewfinderPill(
        icon: WarangGlyphs.close,
        label: 'Close',
        semanticLabel: 'Close camera',
        compact: true,
        onPressed: widget.onClose,
      ),
    );
    final flashPill = Semantics(
      sortKey: const OrdinalSortKey(2),
      child: ViewfinderPill(
        icon: _flashIcon,
        label: _flashShortLabel,
        semanticLabel: _flashSemanticLabel,
        selected: widget.flash != CaptureFlash.off,
        compact: true,
        onPressed: widget.onCycleFlash,
      ),
    );
    final shutter = Semantics(
      sortKey: const OrdinalSortKey(4),
      child: _ShutterButton(onPressed: shutterReady ? widget.onShoot : null),
    );
    final flipPill = canFlip
        ? Semantics(
            sortKey: const OrdinalSortKey(5),
            child: ViewfinderPill(
              icon: WarangGlyphs.refresh,
              label: 'Flip',
              semanticLabel: _flipSemanticLabel,
              compact: true,
              onPressed: widget.onFlip,
            ),
          )
        : const SizedBox(height: 48);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: 12,
          left: controlsOnLeft ? null : 16,
          right: controlsOnLeft ? 16 : null,
          child: closePill,
        ),
        Positioned(
          top: 12,
          bottom: 12,
          left: controlsOnLeft ? 16 : null,
          right: controlsOnLeft ? null : 16,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (!controlsOnLeft && presets.length > 1) ...[
                Semantics(
                  sortKey: const OrdinalSortKey(3),
                  child: _ZoomStrip(
                    presets: presets,
                    currentZoom: widget.zoom,
                    labelFor: _zoomLabel,
                    vertical: true,
                    onSelected: (value) {
                      WarangHaptic.selection.play();
                      widget.onZoomChanged(value);
                    },
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [flashPill, shutter, flipPill],
              ),
              if (controlsOnLeft && presets.length > 1) ...[
                const SizedBox(width: 14),
                Semantics(
                  sortKey: const OrdinalSortKey(3),
                  child: _ZoomStrip(
                    presets: presets,
                    currentZoom: widget.zoom,
                    labelFor: _zoomLabel,
                    vertical: true,
                    onSelected: (value) {
                      WarangHaptic.selection.play();
                      widget.onZoomChanged(value);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Paints a dark translucent mask outside [squareRect] so the 1:1 Warang snap
/// window reads unmistakably while showing soft framing context above/below
/// (or left/right in landscape).
class _SquareWindowMaskPainter extends CustomPainter {
  const _SquareWindowMaskPainter({required this.squareRect});

  final Rect squareRect;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(squareRect);
    canvas.drawPath(
      path,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );
  }

  @override
  bool shouldRepaint(covariant _SquareWindowMaskPainter oldDelegate) =>
      oldDelegate.squareRect != squareRect;
}

/// Dark clay disc that breathes softly while the camera initializes (static
/// under reduced motion). Screen readers hear "Opening camera...".
class _LensCapShimmer extends StatelessWidget {
  const _LensCapShimmer({required this.animation, required this.reduced});

  final Animation<double> animation;
  final bool reduced;

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      label: 'Opening camera...',
      liveRegion: true,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            final t = reduced
                ? 0.5
                : Curves.easeInOut.transform(animation.value);
            final scale = reduced ? 1.0 : 0.96 + 0.06 * t;
            final opacity = reduced ? 0.85 : 0.65 + 0.30 * t;
            return Opacity(
              opacity: opacity,
              child: Transform.scale(scale: scale, child: child),
            );
          },
          child: ClaySurface(
            depth: ClayDepth.clay2,
            color: WarangColors.darkSurface,
            circle: true,
            outline: BorderSide(
              color: WarangColors.darkBoundary.withValues(alpha: 0.45),
              width: 1.5,
            ),
            child: const SizedBox.square(
              dimension: 96,
              child: Center(
                child: WarangIcon(
                  WarangGlyphs.capture,
                  size: 32,
                  color: WarangColors.darkSoft,
                  fillColor: WarangColors.darkSurfaceRaised,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// 76 dp amber clay shutter disc in a 4 dp `surface` outer ring (FEAT-008).
class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onPressed});

  final VoidCallback? onPressed;

  static const diameter = 76.0;

  @override
  Widget build(BuildContext context) => ClayPressable(
    onPressed: onPressed,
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
        child: const SizedBox.square(dimension: diameter),
      ),
    ),
  );
}

/// 64 dp clay focus ring shown at the user's tap-to-focus point.
class _FocusRing extends StatelessWidget {
  const _FocusRing();

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 64,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: WarangColors.lightSurfaceRaised, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
    ),
  );
}

/// Row or column of zoom preset chips derived from `minZoom` and `maxZoom`.
class _ZoomStrip extends StatelessWidget {
  const _ZoomStrip({
    required this.presets,
    required this.currentZoom,
    required this.labelFor,
    required this.onSelected,
    this.vertical = false,
  });

  final List<double> presets;
  final double currentZoom;
  final String Function(double) labelFor;
  final ValueChanged<double> onSelected;
  final bool vertical;

  double _nearestPreset() {
    var best = presets.first;
    var bestDist = (currentZoom - best).abs();
    for (final preset in presets.skip(1)) {
      final dist = (currentZoom - preset).abs();
      if (dist < bestDist) {
        best = preset;
        bestDist = dist;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final active = _nearestPreset();
    final neutrals = WarangNeutrals.of(context);
    final items = [
      for (final preset in presets)
        ClayPressable(
          onPressed: () => onSelected(preset),
          selected: (preset - active).abs() < 0.01,
          semanticLabel: 'Zoom ${labelFor(preset)}',
          builder: (context, press) {
            final selected = (preset - active).abs() < 0.01;
            return ClaySurface(
              depth: selected ? ClayDepth.clay2 : ClayDepth.clay1,
              press: press,
              color: selected ? neutrals.surfaceRaised : neutrals.surface,
              borderRadius: BorderRadius.circular(WarangRadius.pill),
              outline: selected
                  ? BorderSide(color: neutrals.ink, width: 1.5)
                  : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Center(
                    widthFactor: 1,
                    child: ExcludeSemantics(
                      child: Text(
                        labelFor(preset),
                        style: WarangType.meta.copyWith(
                          color: selected ? neutrals.ink : neutrals.inkSoft,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
    ];

    if (vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, item) in items.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            item,
          ],
        ],
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: items,
    );
  }
}

/// Shared `surface` clay pill with icon and label for viewfinder and review
/// photo overlays (min 48x48 dp tap target).
class ViewfinderPill extends StatelessWidget {
  const ViewfinderPill({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.semanticLabel,
    this.selected = false,
    this.compact = false,
  });

  final WarangGlyph icon;
  final String label;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    // At high text scales (up to 200%), compact side pills hide their inline
    // word so they never crowd or overlap the centred shutter while keeping
    // the full semantic label and 48 dp target.
    final hideWord = compact && textScale >= 1.6;
    return ClayPressable(
      onPressed: onPressed,
      selected: selected ? true : null,
      semanticLabel: semanticLabel,
      builder: (context, press) => ClaySurface(
        depth: ClayDepth.clay2,
        press: press,
        borderRadius: BorderRadius.circular(WarangRadius.pill),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: 48,
            minHeight: math.max(48, 48 * math.min(textScale, 1.2)),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: hideWord ? 12 : 14),
            child: Center(
              widthFactor: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WarangIcon(icon, size: 20, selected: selected),
                  if (!hideWord) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: ExcludeSemantics(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: WarangType.button.copyWith(
                            color: neutrals.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
