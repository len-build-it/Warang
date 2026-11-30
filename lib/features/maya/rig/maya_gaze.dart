import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';

import 'maya_painter.dart';
import 'maya_paths.g.dart';

/// Tracks where Gala should look on its screen (FEAT-006 REQ-003).
///
/// Follows any active pointer down on Gala's route via
/// [PointerRouter.addGlobalRoute] without absorbing or interfering with any
/// gesture or control, and falls back to an optional external [gazeTarget]
/// (such as a text caret or a tour highlight).
class MayaGaze {
  MayaGaze({
    required this._eyeOrigin,
    required this._isActive,
    required this._onLookChanged,
    this._onScreenTouch,
    ValueListenable<Offset?>? target,
    this.reach = 160.0,
  }) {
    _attachPointerRoute();
    this.target = target;
  }

  /// Distance in logical pixels at which gaze reaches full deflection (`1.0`).
  final double reach;

  final Offset? Function() _eyeOrigin;
  final bool Function() _isActive;
  final ValueChanged<Offset?> _onLookChanged;
  final VoidCallback? _onScreenTouch;

  ValueListenable<Offset?>? _target;
  int? _activePointer;
  Offset? _pointerPosition;
  bool _attached = false;
  bool _disposed = false;

  /// The current active global target (pointer while down, else [target]).
  Offset? get activeGlobalTarget => _pointerPosition ?? _target?.value;

  ValueListenable<Offset?>? get target => _target;
  set target(ValueListenable<Offset?>? value) {
    if (_target == value) return;
    _target?.removeListener(_onTargetChanged);
    _target = value;
    _target?.addListener(_onTargetChanged);
    refresh();
  }

  /// Computes Gala's eye pivot in global coordinates for a laid-out [box].
  static Offset? eyeOriginFor(RenderBox? box) {
    if (box == null || !box.attached || !box.hasSize || box.size.isEmpty) {
      return null;
    }
    final fit = applyBoxFit(
      BoxFit.contain,
      MayaPainter.canvasRect.size,
      box.size,
    );
    final dest = Alignment.center.inscribe(
      fit.destination,
      Offset.zero & box.size,
    );
    final scale = dest.width / MayaArtCanvas.width;
    final pivot = mayaPartSpecs[MayaPartId.eyesOpen]!.pivot;
    final local = Offset(
      dest.left + pivot.dx * scale,
      dest.top + pivot.dy * scale,
    );
    return box.localToGlobal(local);
  }

  /// Converts a global [target] relative to [eyeOrigin] into a clamped
  /// normalized look vector inside the unit circle (`[-1, 1]` per axis).
  static Offset normalize({
    required Offset eyeOrigin,
    required Offset target,
    double reach = 160.0,
  }) {
    if (reach <= 0) return Offset.zero;
    final delta = (target - eyeOrigin) / reach;
    final dist = delta.distance;
    if (dist <= 1.0) return delta;
    return delta / dist;
  }

  void _attachPointerRoute() {
    if (_attached || _disposed) return;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_handlePointer);
    _attached = true;
  }

  void _handlePointer(PointerEvent event) {
    if (_disposed || !_isActive()) {
      if (_pointerPosition != null) {
        _activePointer = null;
        _pointerPosition = null;
        _onLookChanged(null);
      }
      return;
    }
    if (event is PointerDownEvent) {
      _activePointer = event.pointer;
      _pointerPosition = event.position;
      _onScreenTouch?.call();
      refresh();
    } else if (event is PointerMoveEvent && event.pointer == _activePointer) {
      _pointerPosition = event.position;
      refresh();
    } else if ((event is PointerUpEvent || event is PointerCancelEvent) &&
        event.pointer == _activePointer) {
      _activePointer = null;
      _pointerPosition = null;
      refresh();
    }
  }

  void _onTargetChanged() {
    if (_disposed) return;
    refresh();
  }

  /// Recomputes and forwards the current normalized look vector.
  void refresh() {
    if (_disposed) return;
    if (!_isActive()) {
      _onLookChanged(null);
      return;
    }
    final globalTarget = activeGlobalTarget;
    if (globalTarget == null) {
      _onLookChanged(null);
      return;
    }
    final origin = _eyeOrigin();
    if (origin == null) return;
    _onLookChanged(
      normalize(eyeOrigin: origin, target: globalTarget, reach: reach),
    );
  }

  /// Clears any tracked pointer (e.g. when reduced motion turns on).
  void clearPointer() {
    _activePointer = null;
    _pointerPosition = null;
    refresh();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _target?.removeListener(_onTargetChanged);
    _target = null;
    if (_attached) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_handlePointer);
      _attached = false;
    }
  }
}
