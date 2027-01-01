import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';

import '../../../app/theme/motion.dart';
import '../maya_companion.dart' show MayaFigure, MayaPose;
import 'maya_painter.dart';
import 'maya_paths.g.dart';

/// The independent animation layers that compose Gala's live rig (FEAT-006).
enum MayaLayer { bodyPose, blink, face, gaze, ambient }

/// Touch-zone and gesture reactions played on top of the resting pose
/// (FEAT-006 I3, REQ-004).
enum MayaTouchReaction {
  none,
  bellyGiggle,
  waveLeftWing,
  waveRightWing,
  cameraSnap,
  slowStroke,
  fastFlick,
  morningStretch,
  balanceLean,
  newCardNod,
}

/// One damped harmonic spring value driven by a FEAT-003 [SpringDescription].
class _MayaSpring {
  _MayaSpring(this.description, [double initial = 0])
    : value = initial,
      target = initial;

  final SpringDescription description;
  double value;
  double velocity = 0;
  double target;

  static const double _maxStep = 1 / 120;
  static const double _epsilon = 1e-4;

  void step(double dt) {
    if (dt <= 0) return;
    if ((value - target).abs() < _epsilon && velocity.abs() < _epsilon) {
      value = target;
      velocity = 0;
      return;
    }
    if (dt > 1.5) {
      value = target;
      velocity = 0;
      return;
    }
    var remaining = dt;
    final k = description.stiffness;
    final c = description.damping;
    final m = description.mass;
    while (remaining > 0) {
      final h = remaining > _maxStep ? _maxStep : remaining;
      final accel = (-k * (value - target) - c * velocity) / m;
      velocity += accel * h;
      value += velocity * h;
      remaining -= h;
    }
    if ((value - target).abs() < _epsilon && velocity.abs() < _epsilon) {
      value = target;
      velocity = 0;
    }
  }

  void snap(double v) {
    value = v;
    target = v;
    velocity = 0;
  }
}

enum _AmbientEvent { none, tailFlick, ruffle, preen }

/// Runs Gala's layered state machine on a single ticker (FEAT-006 REQ-002,
/// REQ-006, REQ-007).
///
/// Five independent layers - [MayaLayer.bodyPose], [MayaLayer.blink],
/// [MayaLayer.face], [MayaLayer.gaze], and [MayaLayer.ambient] - compose into
/// [parts] and [rigPose] on every [advance] call. Under [reducedMotion], the
/// machine yields the exact Phase 2 rest pose with zero idle motion or gaze.
class MayaStateMachine extends ChangeNotifier {
  MayaStateMachine({
    MayaPose basePose = MayaPose.idle,
    math.Random? random,
    bool reducedMotion = false,
    bool lookToward = false,
  }) : _random = random ?? math.Random() {
    _basePose = basePose;
    _reducedMotion = reducedMotion;
    _lookToward = lookToward;
    _nextBlinkIn = _initialBlinkDelay();
    _nextGlanceIn = _glanceDelay();
    _nextAmbientIn = _ambientDelay();
    _recompute();
  }

  /// Breathing cycle length (I1, REQ-002).
  static const double breathPeriodSeconds = 3.0;

  /// Idle duration before Gala preens once (I1).
  static const double preenThresholdSeconds = 45.0;

  static const double _blinkCloseSeconds = 0.06;
  static const double _blinkHoldSeconds = 0.04;
  static const double _blinkOpenSeconds = 0.08;
  static const double _blinkTotalSeconds =
      _blinkCloseSeconds + _blinkHoldSeconds + _blinkOpenSeconds;
  static const double _doubleBlinkGapSeconds = 0.12;
  static const double _tailFlickSeconds = 0.42;
  static const double _ruffleSeconds = 0.48;
  static const double _preenSeconds = 1.60;

  // Pivot delta (bellyW - belly) in MayaArtCanvas units so bellyW stays
  // locked onto belly when belly breathes or puffs.
  static const Offset _bellyWDelta = Offset(148.9 - 150.7, 176.9 - 198.5);

  final math.Random _random;

  MayaPose _basePose = MayaPose.idle;
  MayaPose? _reaction;
  bool _reducedMotion = false;
  bool _lookToward = false;
  bool _calm = false;

  // Timed or held reaction progress.
  double _reactionElapsed = 0;
  double _reactionDuration = 0.52;
  double _reactionHold = 0;
  bool _reactionHeld = false;

  // Touch-zone and gesture reaction state (Phase 5, I3).
  MayaTouchReaction _touchReaction = MayaTouchReaction.none;
  double _touchElapsed = 0;
  double _touchDuration = 0.6;
  bool _touchHeld = false;
  double _flickDirection = 1.0;
  double _flashOpacity = 0.0;
  bool _dragging = false;
  double _dragFlapTime = 0.0;
  double _landingSquashElapsed = -1.0;
  static const double _landingSquashSeconds = 0.28;

  // Phase 6 screen-hook channels (Search binoculars sweep/lower, shelf lean,
  // cheer loop).
  bool _searching = false;
  bool _binocularsLowered = false;
  double _searchSweepTime = 0.0;
  final _MayaSpring _binocularsLowerSpring = _MayaSpring(
    WarangMotion.slide.description,
  );
  double _balanceDirection = 1.0;
  double _cheerTime = 0.0;

  // Breathing layer.
  double _breathTime = 0;
  double _breathValue = 0;

  // Blink layer.
  double _nextBlinkIn = 0;
  bool _blinking = false;
  bool _isSecondBlink = false;
  double _blinkElapsed = 0;
  double _blinkProgress = 0;
  int _blinkCount = 0;

  // Gaze / glance layer.
  Offset? _externalLook;
  double _nextGlanceIn = 0;
  bool _glancing = false;
  double _glanceRemaining = 0;
  Offset _glanceTarget = Offset.zero;
  final _MayaSpring _lookX = _MayaSpring(WarangMotion.slide.description);
  final _MayaSpring _lookY = _MayaSpring(WarangMotion.slide.description);

  // Ambient layer (tail flick, ruffle, 45 s preen).
  double _nextAmbientIn = 0;
  _AmbientEvent _ambient = _AmbientEvent.none;
  double _ambientElapsed = 0;
  double _sinceLastTouch = 0;
  bool _preenedSinceTouch = false;
  int _preenCount = 0;

  // Spring-driven crossfade & follow-through channels (FEAT-003 spring tokens).
  final _MayaSpring _puffSpring = _MayaSpring(WarangMotion.release.description);
  final _MayaSpring _headAngleSpring = _MayaSpring(
    WarangMotion.sheet.description,
  );
  final _MayaSpring _headYSpring = _MayaSpring(WarangMotion.sheet.description);
  final _MayaSpring _leftWingSpring = _MayaSpring(
    WarangMotion.release.description,
  );
  final _MayaSpring _rightWingSpring = _MayaSpring(
    WarangMotion.release.description,
  );

  double _prevBodyY = 0;

  Set<MayaPartId> _parts = const {};
  MayaRigPose _rigPose = MayaRigPose.rest;

  MayaPose get basePose => _basePose;
  set basePose(MayaPose value) {
    if (_basePose == value) return;
    _basePose = value;
    _recompute();
    notifyListeners();
  }

  MayaPose? get reaction => _reaction;
  MayaPose get activePose => _reaction ?? _basePose;

  /// Active touch-zone or gesture reaction overlay.
  MayaTouchReaction get touchReaction => _touchReaction;

  /// Camera flash burst strength (`0.0` to `1.0`), drawn at the camera's
  /// flash bulb (see `MayaPainter.flash`).
  double get flashOpacity => _flashOpacity;

  /// Whether Gala is currently held in a drag gesture.
  bool get isDragging => _dragging;

  /// Whether Gala is sweeping its binoculars in Search (Phase 6, I2).
  bool get isSearching => _searching;

  /// Whether Gala has lowered its binoculars after a search (Phase 6, I2).
  bool get binocularsLowered => _binocularsLowered;

  /// Current binocular-lower blend in `[0.0, 1.0]` (`0` raised, `1` lowered).
  double get binocularsLowerProgress => _binocularsLowerSpring.value;

  bool get reducedMotion => _reducedMotion;
  set reducedMotion(bool value) {
    if (_reducedMotion == value) return;
    _reducedMotion = value;
    if (value) {
      _blinking = false;
      _blinkProgress = 0;
      _glancing = false;
      _glanceTarget = Offset.zero;
      _ambient = _AmbientEvent.none;
      _touchReaction = MayaTouchReaction.none;
      _touchHeld = false;
      _flashOpacity = 0;
      _dragging = false;
      _landingSquashElapsed = -1;
      _searching = false;
      _binocularsLowered = false;
      _binocularsLowerSpring.snap(0);
      _lookX.snap(0);
      _lookY.snap(0);
      _headAngleSpring.snap(0);
      _headYSpring.snap(0);
      _leftWingSpring.snap(0);
      _rightWingSpring.snap(0);
      _puffSpring.snap(0);
    }
    _recompute();
    notifyListeners();
  }

  bool get lookToward => _lookToward;
  set lookToward(bool value) {
    if (_lookToward == value) return;
    _lookToward = value;
    _recompute();
    notifyListeners();
  }

  bool get calm => _calm;

  /// Current breath phase in `[0.0, 1.0]` (0 at exhale, 1 at inhale peak).
  double get breathValue => _breathValue;

  /// Current blink crossfade in `[0.0, 1.0]` (0 open, 1 closed).
  double get blinkProgress => _blinkProgress;

  /// Total blinks started since creation.
  int get blinkCount => _blinkCount;

  /// Whether Gala is mid-blink.
  bool get isBlinking => _blinking;

  /// Eased gaze vector in `[-1.0, 1.0]` on each axis.
  Offset get look => Offset(_lookX.value, _lookY.value);

  /// Whether an idle glance is currently active.
  bool get isGlancing => _glancing;

  /// Whether a tail flick is currently playing.
  bool get isTailFlicking => _ambient == _AmbientEvent.tailFlick;

  /// Whether a feather ruffle is currently playing.
  bool get isRuffling => _ambient == _AmbientEvent.ruffle;

  /// Whether a preen is currently playing.
  bool get isPreening => _ambient == _AmbientEvent.preen;

  /// Total preens triggered since creation.
  int get preenCount => _preenCount;

  /// Elapsed time without a touch on Gala's screen.
  Duration get idleDuration =>
      Duration(microseconds: (_sinceLastTouch * 1e6).round());

  /// Visible parts for the current frame.
  Set<MayaPartId> get parts => _parts;

  /// Composed per-part transforms for the current frame.
  MayaRigPose get rigPose => _rigPose;

  /// Sets an external normalized gaze target in `[-1, 1]` x `[-1, 1]`, or
  /// `null` to return to idle glancing and centre.
  void setExternalLook(Offset? normalized) {
    if (normalized == null) {
      if (_externalLook == null) return;
      _externalLook = null;
    } else {
      final clamped = Offset(
        normalized.dx.clamp(-1.0, 1.0),
        normalized.dy.clamp(-1.0, 1.0),
      );
      if (_externalLook == clamped) return;
      _externalLook = clamped;
      _glancing = false;
      _glanceTarget = Offset.zero;
    }
    _recompute();
    notifyListeners();
  }

  /// Records a touch on Gala's screen, resetting the 45 s preen timer.
  void notifyTouch() {
    _sinceLastTouch = 0;
    _preenedSinceTouch = false;
    if (_ambient == _AmbientEvent.preen) {
      _ambient = _AmbientEvent.none;
      _ambientElapsed = 0;
      _recompute();
      notifyListeners();
    }
  }

  /// Starts a pose reaction. When [held] is true (e.g. long press), it stays
  /// active until [endHeldReaction] is called.
  void startReaction(
    MayaPose reaction, {
    bool calm = false,
    Duration duration = const Duration(milliseconds: 520),
    Duration hold = Duration.zero,
    bool held = false,
  }) {
    notifyTouch();
    _touchReaction = MayaTouchReaction.none;
    _touchHeld = false;
    _flashOpacity = 0;
    _reaction = reaction;
    _calm = calm;
    _reactionElapsed = 0;
    _reactionDuration = duration.inMicroseconds / 1e6;
    _reactionHold = hold.inMicroseconds / 1e6;
    _reactionHeld = held;
    if (reaction == MayaPose.puffed) {
      _puffSpring.target = 1;
      if (_reducedMotion) _puffSpring.snap(1);
    }
    _recompute();
    notifyListeners();
  }

  /// Starts a touch-zone or gesture reaction (I3, REQ-004).
  void startTouchReaction(
    MayaTouchReaction reaction, {
    bool calm = false,
    Duration? duration,
    bool held = false,
    double flickDirection = 1.0,
  }) {
    notifyTouch();
    _reaction = null;
    _reactionHeld = false;
    _calm = calm;
    _touchReaction = reaction;
    _touchElapsed = 0;
    _touchHeld = held;
    _flickDirection = flickDirection >= 0 ? 1.0 : -1.0;
    _touchDuration =
        (duration ?? _defaultTouchDuration(reaction)).inMicroseconds / 1e6;
    _flashOpacity = 0;
    _recompute();
    notifyListeners();
  }

  /// Ends a held slow stroke with a brief content bounce.
  void endSlowStroke() {
    if (_touchReaction != MayaTouchReaction.slowStroke) return;
    _touchHeld = false;
    _touchElapsed = 0;
    _touchDuration = 0.42;
    _recompute();
    notifyListeners();
  }

  /// Clears a touch reaction if it still matches [reaction].
  void clearTouchReaction(MayaTouchReaction reaction) {
    if (_touchReaction != reaction) return;
    _touchReaction = MayaTouchReaction.none;
    _touchHeld = false;
    _flashOpacity = 0;
    _recompute();
    notifyListeners();
  }

  /// Toggles wing-flapping while Gala is being dragged.
  void setDragging(bool dragging) {
    if (_dragging == dragging) return;
    _dragging = dragging;
    if (dragging) {
      notifyTouch();
      _dragFlapTime = 0;
    }
    _recompute();
    notifyListeners();
  }

  /// Plays a brief landing squash after Gala springs back from a drag.
  void triggerLandingSquash() {
    if (_reducedMotion) return;
    _landingSquashElapsed = 0;
    _recompute();
    notifyListeners();
  }

  /// Sets whether Gala is actively sweeping its binoculars while the user
  /// types in Search (I2). When [searching] turns from true to false, Gala
  /// lowers the binoculars cleanly.
  void setSearching(bool searching) {
    if (_reducedMotion) return;
    if (_searching == searching) return;
    final wasSearching = _searching;
    _searching = searching;
    if (searching) {
      _binocularsLowered = false;
      _binocularsLowerSpring.target = 0;
    } else if (wasSearching) {
      _binocularsLowered = true;
      _binocularsLowerSpring.target = 1;
    }
    _recompute();
    notifyListeners();
  }

  /// Plays the morning stretch with both wings once per day (I4).
  void triggerMorningStretch() {
    if (_reducedMotion) return;
    startTouchReaction(MayaTouchReaction.morningStretch);
  }

  /// Leans and flaps once to keep balance when the Trips shelf scrolls (I2).
  void triggerBalanceLean(double scrollDelta) {
    if (_reducedMotion) return;
    if (_touchReaction == MayaTouchReaction.balanceLean) return;
    _balanceDirection = scrollDelta >= 0 ? 1.0 : -1.0;
    startTouchReaction(MayaTouchReaction.balanceLean);
  }

  /// Looks down toward a newly arrived trip card and nods (I2).
  void triggerNewCardNod() {
    if (_reducedMotion) return;
    startTouchReaction(MayaTouchReaction.newCardNod);
  }

  static Duration _defaultTouchDuration(MayaTouchReaction reaction) =>
      switch (reaction) {
        MayaTouchReaction.bellyGiggle => const Duration(milliseconds: 760),
        MayaTouchReaction.waveLeftWing ||
        MayaTouchReaction.waveRightWing => const Duration(milliseconds: 900),
        MayaTouchReaction.cameraSnap => const Duration(milliseconds: 700),
        MayaTouchReaction.slowStroke => const Duration(milliseconds: 450),
        MayaTouchReaction.fastFlick => const Duration(milliseconds: 720),
        MayaTouchReaction.morningStretch => const Duration(milliseconds: 1200),
        MayaTouchReaction.balanceLean => const Duration(milliseconds: 580),
        MayaTouchReaction.newCardNod => const Duration(milliseconds: 720),
        MayaTouchReaction.none => Duration.zero,
      };

  /// Clears a held reaction (or any current reaction) and lets springs settle.
  void endHeldReaction() {
    if (_reaction == null && !_reactionHeld) return;
    _reactionHeld = false;
    _reaction = null;
    _puffSpring.target = 0;
    if (_reducedMotion) _puffSpring.snap(0);
    _recompute();
    notifyListeners();
  }

  /// Clears the reaction immediately if it still matches [reaction].
  void clearReaction(MayaPose reaction) {
    if (_reaction != reaction) return;
    _reaction = null;
    _reactionHeld = false;
    _puffSpring.target = 0;
    _recompute();
    notifyListeners();
  }

  /// Advances all active layers by [delta].
  void advance(Duration delta) {
    final dt = delta.inMicroseconds / 1e6;
    if (dt <= 0) return;

    if (_reducedMotion) {
      // Under reduced motion no idle layers or springs tick.
      return;
    }

    _stepReaction(dt);
    _stepBreathing(dt);
    _stepBlink(dt);
    _stepGlanceAndGaze(dt);
    _stepAmbient(dt);

    final oldParts = _parts;
    final oldPose = _rigPose;
    _recompute(dt: dt);
    if (!setEquals(oldParts, _parts) || oldPose != _rigPose) {
      notifyListeners();
    }
  }

  double _initialBlinkDelay() => 2.0 + _random.nextDouble() * 3.5;
  double _blinkDelay() => 2.0 + _random.nextDouble() * 4.0;
  double _glanceDelay() => 6.0 + _random.nextDouble() * 6.0;
  double _ambientDelay() => 8.0 + _random.nextDouble() * 7.0;

  bool get _isAwake =>
      activePose != MayaPose.sleepy && activePose != MayaPose.dizzy;

  bool get _canBlink =>
      _isAwake &&
      activePose != MayaPose.binoculars &&
      activePose != MayaPose.hop &&
      activePose != MayaPose.cheer &&
      _touchReaction == MayaTouchReaction.none &&
      _ambient != _AmbientEvent.preen;

  void _stepReaction(double dt) {
    if (_dragging) {
      _dragFlapTime += dt;
    }
    if (_searching && activePose == MayaPose.binoculars) {
      _searchSweepTime += dt;
    }
    if (_basePose == MayaPose.cheer) {
      _cheerTime += dt;
    }
    _binocularsLowerSpring.step(dt);
    if (_landingSquashElapsed >= 0) {
      _landingSquashElapsed += dt;
      if (_landingSquashElapsed >= _landingSquashSeconds) {
        _landingSquashElapsed = -1;
      }
    }
    if (_touchReaction != MayaTouchReaction.none) {
      _touchElapsed += dt;
      if (!_touchHeld && _touchElapsed >= _touchDuration) {
        _touchReaction = MayaTouchReaction.none;
        _touchElapsed = 0;
        _flashOpacity = 0;
      }
    } else {
      _flashOpacity = 0;
    }

    if (_reaction == null) {
      _puffSpring.target = 0;
      _puffSpring.step(dt);
      return;
    }
    if (_reaction == MayaPose.puffed) {
      _puffSpring.target = 1;
      _puffSpring.step(dt);
    } else {
      _puffSpring.target = 0;
      _puffSpring.step(dt);
    }
    if (_reactionHeld) return;
    _reactionElapsed += dt;
    if (_reactionElapsed >= _reactionDuration + _reactionHold) {
      _reaction = null;
      _reactionElapsed = 0;
    }
  }

  void _stepBreathing(double dt) {
    _breathTime = (_breathTime + dt) % breathPeriodSeconds;
    _breathValue =
        0.5 - 0.5 * math.cos(2 * math.pi * _breathTime / breathPeriodSeconds);
  }

  void _stepBlink(double dt) {
    if (!_canBlink) {
      _blinking = false;
      _blinkProgress = 0;
      return;
    }
    if (_blinking) {
      _blinkElapsed += dt;
      if (_blinkElapsed >= _blinkTotalSeconds) {
        _blinking = false;
        _blinkElapsed = 0;
        _blinkProgress = 0;
        if (!_isSecondBlink && _random.nextDouble() < 0.25) {
          _isSecondBlink = true;
          _nextBlinkIn = _doubleBlinkGapSeconds;
        } else {
          _isSecondBlink = false;
          _nextBlinkIn = _blinkDelay();
        }
      } else if (_blinkElapsed < _blinkCloseSeconds) {
        _blinkProgress = _blinkElapsed / _blinkCloseSeconds;
      } else if (_blinkElapsed < _blinkCloseSeconds + _blinkHoldSeconds) {
        _blinkProgress = 1.0;
      } else {
        final openElapsed =
            _blinkElapsed - _blinkCloseSeconds - _blinkHoldSeconds;
        _blinkProgress = (1.0 - openElapsed / _blinkOpenSeconds).clamp(
          0.0,
          1.0,
        );
      }
      return;
    }

    _nextBlinkIn -= dt;
    if (_nextBlinkIn <= 0) {
      _blinking = true;
      _blinkElapsed = (-_nextBlinkIn).clamp(0.0, _blinkTotalSeconds * 0.9);
      _blinkCount++;
      if (_blinkElapsed < _blinkCloseSeconds) {
        _blinkProgress = _blinkElapsed / _blinkCloseSeconds;
      } else if (_blinkElapsed < _blinkCloseSeconds + _blinkHoldSeconds) {
        _blinkProgress = 1.0;
      } else {
        final openElapsed =
            _blinkElapsed - _blinkCloseSeconds - _blinkHoldSeconds;
        _blinkProgress = (1.0 - openElapsed / _blinkOpenSeconds).clamp(
          0.0,
          1.0,
        );
      }
    }
  }

  void _stepGlanceAndGaze(double dt) {
    if (!_isAwake || _ambient == _AmbientEvent.preen) {
      _glancing = false;
      _glanceTarget = Offset.zero;
      _lookX.target = 0;
      _lookY.target = 0;
      _lookX.step(dt);
      _lookY.step(dt);
      return;
    }

    if (_externalLook case final external?) {
      _glancing = false;
      _lookX.target = external.dx;
      _lookY.target = external.dy;
      _lookX.step(dt);
      _lookY.step(dt);
      return;
    }

    if (_glancing) {
      _glanceRemaining -= dt;
      if (_glanceRemaining <= 0) {
        _glancing = false;
        _glanceTarget = Offset.zero;
        _nextGlanceIn = _glanceDelay();
      }
    } else {
      _nextGlanceIn -= dt;
      if (_nextGlanceIn <= 0) {
        _glancing = true;
        _glanceRemaining = 1.0 + _random.nextDouble() * 0.6;
        final sign = _random.nextBool() ? 1.0 : -1.0;
        final dx = sign * (0.35 + _random.nextDouble() * 0.5);
        final dy = (_random.nextDouble() * 2 - 1) * 0.45;
        _glanceTarget = Offset(dx, dy);
      }
    }

    final baseLook = _lookToward ? const Offset(-0.45, 0.25) : Offset.zero;
    final target = _glancing ? _glanceTarget : baseLook;
    _lookX.target = target.dx;
    _lookY.target = target.dy;
    _lookX.step(dt);
    _lookY.step(dt);
  }

  void _stepAmbient(double dt) {
    _sinceLastTouch += dt;

    if (_ambient != _AmbientEvent.none) {
      _ambientElapsed += dt;
      final duration = switch (_ambient) {
        _AmbientEvent.tailFlick => _tailFlickSeconds,
        _AmbientEvent.ruffle => _ruffleSeconds,
        _AmbientEvent.preen => _preenSeconds,
        _AmbientEvent.none => 0.0,
      };
      if (_ambientElapsed >= duration) {
        _ambient = _AmbientEvent.none;
        _ambientElapsed = 0;
        _nextAmbientIn = _ambientDelay();
      }
      return;
    }

    // Preen once after 45 s with no touch on Gala's screen.
    if (_sinceLastTouch >= preenThresholdSeconds &&
        !_preenedSinceTouch &&
        _isAwake &&
        _reaction == null &&
        activePose != MayaPose.binoculars) {
      _ambient = _AmbientEvent.preen;
      _ambientElapsed = 0;
      _preenedSinceTouch = true;
      _preenCount++;
      return;
    }

    if (!_isAwake || _reaction != null) return;

    _nextAmbientIn -= dt;
    if (_nextAmbientIn <= 0) {
      _ambient = _random.nextDouble() < 0.55
          ? _AmbientEvent.tailFlick
          : _AmbientEvent.ruffle;
      _ambientElapsed = 0;
    }
  }

  void _recompute({double dt = 0}) {
    final pose = activePose;
    if (_reducedMotion) {
      _parts = MayaFigure.partsFor(pose);
      _rigPose = MayaRigPose.rest;
      return;
    }

    final amplitude = _calm ? 0.4 : 1.0;

    // 1. BodyPose layer: breathing + active pose & touch reactions.
    var bodyScaleX = 1.0 + 0.015 * _breathValue;
    var bodyScaleY = 1.0 + 0.015 * _breathValue;
    var bodyX = 0.0;
    var bodyY = -1.8 * _breathValue;
    var bodyAngle = 0.0;
    var bellyExtraScale = 1.0 + 0.008 * _breathValue;

    var targetHeadAngle = _lookX.value * 0.06;
    var targetHeadOffset = Offset(_lookX.value * 1.5, _lookY.value * 1.0);
    var targetLeftWing = 0.0;
    var targetRightWing = 0.0;
    // Fast wing beats added after the follow-through springs, which would
    // otherwise smooth a quick wave or flutter down to a twitch.
    var leftWingBeat = 0.0;
    var rightWingBeat = 0.0;
    var tailAngle = 0.0;
    var leftFootAngle = 0.0;
    var rightFootAngle = 0.0;
    var cameraOffset = Offset.zero;
    var cameraAngle = 0.0;
    var binocularsOffset = Offset.zero;
    var binocularsAngle = 0.0;
    var cheeksOpacity = 0.78;
    var cheeksScale = 1.0;
    _flashOpacity = 0.0;

    // Pose reaction contributions.
    final reactionT = _reactionDuration > 0
        ? (_reactionElapsed / _reactionDuration).clamp(0.0, 1.0)
        : 1.0;

    switch (_reaction) {
      case MayaPose.hop:
        final arc = math.sin(reactionT * math.pi);
        bodyY -= 34.0 * amplitude * arc;
        targetLeftWing -= 0.22 * amplitude * arc;
        targetRightWing += 0.22 * amplitude * arc;
        cheeksOpacity = 1.0;
        cheeksScale = 1.1;
      case MayaPose.cheer:
        final arc = math.sin(reactionT * math.pi);
        bodyY -= 32.0 * amplitude * arc;
        final flap = math.sin(reactionT * math.pi * 4);
        targetLeftWing -= 0.28 * amplitude * flap.abs();
        targetRightWing += 0.34 * amplitude * flap;
        cheeksOpacity = 1.0;
        cheeksScale = 1.12;
      case MayaPose.dizzy:
        final totalDizzy = _reactionDuration + _reactionHold;
        final fullU = totalDizzy > 0
            ? (_reactionElapsed / totalDizzy).clamp(0.0, 1.0)
            : 1.0;
        if (fullU < 0.78) {
          final u = fullU / 0.78;
          final decay = 1.0 - u * 0.4;
          targetHeadAngle +=
              0.24 * amplitude * math.sin(u * math.pi * 6) * decay;
          bodyAngle += 0.08 * amplitude * math.sin(u * math.pi * 4) * decay;
        } else {
          // Quick head shake-off at the end of dizzy (I3).
          final u = (fullU - 0.78) / 0.22;
          targetHeadAngle +=
              0.20 * amplitude * math.sin(u * math.pi * 4) * (1.0 - u);
          targetLeftWing -= 0.12 * amplitude * math.sin(u * math.pi);
          targetRightWing += 0.12 * amplitude * math.sin(u * math.pi);
        }
      case MayaPose.puffed:
      case null:
      default:
        break;
    }

    // Touch-zone and gesture reaction contributions (I3).
    if (_touchReaction != MayaTouchReaction.none) {
      final u = _touchDuration > 0
          ? (_touchElapsed / _touchDuration).clamp(0.0, 1.0)
          : 1.0;
      final env = math.sin(u * math.pi);
      switch (_touchReaction) {
        case MayaTouchReaction.bellyGiggle:
          // Doubles over laughing: hunches down, wiggles side to side with
          // little bounces, and flaps both wings against the belly.
          final wiggle = math.sin(u * math.pi * 6) * env;
          final bounce = math.sin(u * math.pi * 6).abs() * env;
          bodyAngle += 0.22 * amplitude * wiggle;
          bodyY += 5.0 * amplitude * env - 9.0 * amplitude * bounce;
          bodyScaleX += 0.07 * amplitude * bounce;
          bodyScaleY -= 0.06 * amplitude * bounce;
          bellyExtraScale += 0.07 * amplitude * env;
          targetHeadAngle -= 0.10 * amplitude * wiggle;
          targetHeadOffset += Offset(0, 5.0 * amplitude * env);
          leftWingBeat -= 0.30 * amplitude * bounce;
          rightWingBeat += 0.30 * amplitude * bounce;
          cheeksOpacity = 1.0;
          cheeksScale = 1.2;
        case MayaTouchReaction.waveLeftWing:
        case MayaTouchReaction.waveRightWing:
          // Raises the tapped wing high, waves it three times, and leans
          // toward it with a head tilt.
          final side = _touchReaction == MayaTouchReaction.waveLeftWing
              ? -1.0
              : 1.0;
          final raise = u < 0.2
              ? u / 0.2
              : u > 0.8
              ? (1.0 - u) / 0.2
              : 1.0;
          final wave = u < 0.2 || u > 0.8
              ? 0.0
              : math.sin((u - 0.2) / 0.6 * math.pi * 6);
          // A positive left angle and a negative right angle lift a wing
          // tip; the camera wing moves less so the camera stays clear of
          // the head.
          if (side < 0) {
            targetLeftWing += 0.16 * raise * amplitude;
            leftWingBeat += 0.18 * wave * raise * amplitude;
          } else {
            // The right wing swings out and back: lifted much further, its
            // tip would slip behind the head.
            targetRightWing += 0.05 * raise * amplitude;
            rightWingBeat -= 0.36 * wave * raise * amplitude;
          }
          bodyAngle += side * 0.07 * amplitude * raise;
          bodyY -= 4.0 * amplitude * raise;
          targetHeadAngle += side * 0.12 * amplitude * raise;
          cheeksOpacity = 1.0;
          cheeksScale = 1.12;
        case MayaTouchReaction.cameraSnap:
          final lift = u < 0.25
              ? u / 0.25
              : u > 0.7
              ? (1.0 - u) / 0.3
              : 1.0;
          targetLeftWing -= 0.24 * amplitude * lift;
          cameraOffset = Offset(
            6.0 * amplitude * lift,
            -14.0 * amplitude * lift,
          );
          cameraAngle = 0.12 * amplitude * lift;
          targetHeadAngle -= 0.07 * amplitude * lift;
          // The camera fires once it is up: a fast pop, then a fade.
          if (u >= 0.2 && u <= 0.5) {
            final fu = (u - 0.2) / 0.3;
            _flashOpacity = fu < 0.2
                ? fu / 0.2
                : math.pow(1 - (fu - 0.2) / 0.8, 2).toDouble();
          }
          cheeksOpacity = 1.0;
        case MayaTouchReaction.slowStroke:
          if (_touchHeld) {
            // Content fluff and gentle purr-bounce while being stroked.
            final sway = math.sin(_touchElapsed * 7.0);
            bodyScaleX += 0.05;
            bodyScaleY += 0.03;
            bodyY += 2.5 + 1.5 * sway;
            targetLeftWing -= 0.12;
            targetRightWing += 0.12;
            targetHeadAngle += 0.05 * sway;
          } else {
            // Content little bounce on release.
            final bounce = math.sin(u * math.pi);
            bodyY -= 12.0 * bounce;
            bodyScaleX += 0.04 * (1.0 - bounce) * env;
            bodyScaleY -= 0.03 * (1.0 - bounce) * env;
            targetLeftWing -= 0.10 * bounce;
            targetRightWing += 0.10 * bounce;
          }
          cheeksOpacity = 1.0;
          cheeksScale = 1.14;
        case MayaTouchReaction.fastFlick:
          // Short flutter loop strictly inside Gala's own box, landing back on spot.
          final theta = u * math.pi * 2;
          final radius = env;
          bodyX += _flickDirection * 24.0 * math.sin(theta) * radius;
          bodyY -= 24.0 * (1.0 - math.cos(theta)) * 0.5 * radius;
          bodyAngle += _flickDirection * 0.18 * math.cos(theta) * radius;
          final flap = math.sin(u * math.pi * 8).abs();
          leftWingBeat -= 0.55 * flap * radius;
          rightWingBeat += 0.55 * flap * radius;
          targetLeftWing -= 0.20 * radius;
          targetRightWing += 0.20 * radius;
          if (u > 0.84) {
            final lu = (u - 0.84) / 0.16;
            final sq = math.sin(lu * math.pi);
            bodyScaleX += 0.07 * sq;
            bodyScaleY -= 0.07 * sq;
          }
          cheeksOpacity = 1.0;
        case MayaTouchReaction.morningStretch:
          // Wide stretch with both wings once on the first morning view (I4).
          final stretch = u < 0.25
              ? u / 0.25
              : u > 0.75
              ? (1.0 - u) / 0.25
              : 1.0;
          bodyScaleY += 0.05 * stretch;
          bodyScaleX -= 0.02 * stretch;
          bodyY -= 6.0 * stretch;
          targetLeftWing -= 0.44 * stretch;
          targetRightWing += 0.44 * stretch;
          targetHeadOffset += Offset(0, -4.0 * stretch);
          cheeksOpacity = 1.0;
        case MayaTouchReaction.balanceLean:
          // Leans and flaps once to keep balance when the shelf scrolls (I2).
          final lean = math.sin(u * math.pi);
          bodyAngle += _balanceDirection * 0.14 * lean;
          final flap = math.sin(u * math.pi * 2) * lean;
          targetLeftWing -= 0.34 * flap.abs() + 0.14 * lean;
          targetRightWing += 0.34 * flap.abs() + 0.14 * lean;
          targetHeadAngle -= _balanceDirection * 0.06 * lean;
        case MayaTouchReaction.newCardNod:
          // Looks down at a newly arrived trip card and gives a warm nod (I2).
          final nod = math.sin(u * math.pi * 2) * env;
          targetHeadOffset += Offset(-3.0 * env, 7.0 * env + 4.0 * nod.abs());
          targetHeadAngle += 0.12 * nod;
          cheeksOpacity = 1.0;
          cheeksScale = 1.08;
        case MayaTouchReaction.none:
          break;
      }
    }

    // Dragging: wings flap while held and feet dangle slightly (I3).
    if (_dragging) {
      final flap = math.sin(_dragFlapTime * 18.0);
      targetLeftWing -= 0.34 * flap;
      targetRightWing += 0.34 * flap;
      leftFootAngle = 0.12 * flap;
      rightFootAngle = -0.12 * flap;
    }

    // Landing squash after drag release (I3).
    if (_landingSquashElapsed >= 0) {
      final su = (_landingSquashElapsed / _landingSquashSeconds).clamp(
        0.0,
        1.0,
      );
      final squash = math.sin(su * math.pi) * (1.0 - su * 0.35);
      bodyScaleX += 0.08 * squash;
      bodyScaleY -= 0.08 * squash;
      bodyY += 4.0 * squash;
    }

    // Continuous puffed spring (smoothly puffs up and settles on release).
    final puff = _puffSpring.value;
    if (puff.abs() > 1e-4) {
      bodyScaleX += 0.10 * puff;
      bodyScaleY += 0.10 * puff;
      bellyExtraScale += 0.04 * puff;
      targetLeftWing -= 0.14 * puff;
      targetRightWing += 0.14 * puff;
    }

    // Base pose subtle life and Phase 6 screen hooks.
    if (_reaction == null && _touchReaction == MayaTouchReaction.none) {
      switch (_basePose) {
        case MayaPose.sleepy:
          targetHeadAngle += 0.04 * _breathValue;
          targetHeadOffset += Offset(0, 2.0 * _breathValue);
        case MayaPose.footTap:
          rightFootAngle =
              -0.14 *
              math
                  .sin(2 * math.pi * _breathTime * 2 / breathPeriodSeconds)
                  .abs();
        case MayaPose.cheer:
          // Milestone toast: cheer with flapping wings (I4), keeping party hat.
          final flap = math.sin(_cheerTime * 11.0);
          final hop = math.sin(_cheerTime * 5.5).abs();
          bodyY -= 14.0 * hop;
          targetLeftWing -= 0.30 * flap.abs() + 0.10;
          targetRightWing += 0.34 * flap + 0.12;
          cheeksOpacity = 1.0;
          cheeksScale = 1.12;
        case MayaPose.binoculars:
          final lower = _binocularsLowerSpring.value.clamp(0.0, 1.0);
          if (_searching) {
            final sweep = math.sin(_searchSweepTime * 4.5);
            targetHeadAngle += 0.14 * sweep;
            targetHeadOffset += Offset(4.0 * sweep, -1.5 * sweep.abs());
            binocularsOffset = Offset(5.5 * sweep, -2.0 * sweep.abs());
            binocularsAngle = 0.05 * sweep;
          } else if (lower > 0.01) {
            // Down from the eyes; past halfway the wing holds them instead.
            binocularsOffset = Offset(-10.0 * lower, 24.0 * lower);
          }
        default:
          break;
      }
    }

    // Ambient layer contributions (tail flick, ruffle, preen).
    switch (_ambient) {
      case _AmbientEvent.tailFlick:
        final u = (_ambientElapsed / _tailFlickSeconds).clamp(0.0, 1.0);
        tailAngle += 0.24 * math.sin(u * math.pi * 2.5) * (1.0 - u * 0.3);
      case _AmbientEvent.ruffle:
        final u = (_ambientElapsed / _ruffleSeconds).clamp(0.0, 1.0);
        final env = math.sin(u * math.pi);
        final flutter = math.sin(u * math.pi * 5) * env;
        targetLeftWing -= 0.14 * flutter;
        targetRightWing += 0.14 * flutter;
        bodyScaleX += 0.02 * env;
        bodyScaleY += 0.02 * env;
      case _AmbientEvent.preen:
        final u = (_ambientElapsed / _preenSeconds).clamp(0.0, 1.0);
        final env = u < 0.2
            ? u / 0.2
            : u > 0.8
            ? (1.0 - u) / 0.2
            : 1.0;
        final bob = math.sin(u * math.pi * 6) * 0.05 * env;
        targetHeadAngle += 0.22 * env + bob;
        targetHeadOffset += Offset(6.0 * env, 8.0 * env);
        targetRightWing -= 0.26 * env;
        targetLeftWing += 0.08 * env;
      case _AmbientEvent.none:
        break;
    }

    // Follow-through: head and wings lag body vertical velocity via springs.
    final bodyVelocityY = dt > 1e-4 ? (bodyY - _prevBodyY) / dt : 0.0;
    _prevBodyY = bodyY;
    final wingDrag = (-bodyVelocityY * 0.0014).clamp(-0.22, 0.22);

    _headAngleSpring.target = targetHeadAngle;
    _headYSpring.target =
        targetHeadOffset.dy + (bodyVelocityY * 0.008).clamp(-4.0, 4.0);
    _leftWingSpring.target = targetLeftWing - wingDrag;
    _rightWingSpring.target = targetRightWing + wingDrag;
    if (dt > 0) {
      _headAngleSpring.step(dt);
      _headYSpring.step(dt);
      _leftWingSpring.step(dt);
      _rightWingSpring.step(dt);
    }

    // Face & blink layers: start from Phase 2 partsFor(pose) for props & body,
    // then select live eyes and beak.
    final baseParts = MayaFigure.partsFor(pose);
    final nextParts = Set<MayaPartId>.of(baseParts)
      ..remove(MayaPartId.eyesHappy)
      ..remove(MayaPartId.eyesOpen)
      ..remove(MayaPartId.eyesClosed)
      ..remove(MayaPartId.eyesSwirl)
      ..remove(MayaPartId.beakOpen)
      ..remove(MayaPartId.beakClosed);

    final transforms = <MayaPartId, MayaPartTransform>{};

    final looksThrough =
        pose == MayaPose.binoculars && _binocularsLowerSpring.value < 0.5;
    if (pose == MayaPose.binoculars && !looksThrough) {
      // Lowered: the same wing holds the binoculars, as it does the camera.
      nextParts
        ..remove(MayaPartId.wingRaised)
        ..remove(MayaPartId.propBinoculars)
        ..add(MayaPartId.leftWing)
        ..add(MayaPartId.propBinocularsHeld);
    }

    // Eye & beak selection.
    if (looksThrough) {
      nextParts.add(MayaPartId.beakClosed);
    } else if (pose == MayaPose.dizzy) {
      nextParts.add(MayaPartId.eyesSwirl);
      nextParts.add(MayaPartId.beakOpen);
    } else if (pose == MayaPose.sleepy) {
      nextParts.add(MayaPartId.eyesClosed);
      nextParts.add(MayaPartId.beakClosed);
    } else if (_touchReaction == MayaTouchReaction.bellyGiggle) {
      nextParts.add(MayaPartId.eyesClosed);
      nextParts.add(MayaPartId.beakOpen);
    } else if (_touchReaction == MayaTouchReaction.slowStroke ||
        _ambient == _AmbientEvent.preen) {
      nextParts.add(MayaPartId.eyesClosed);
      nextParts.add(MayaPartId.beakClosed);
    } else if (pose == MayaPose.hop ||
        pose == MayaPose.cheer ||
        _touchReaction == MayaTouchReaction.waveLeftWing ||
        _touchReaction == MayaTouchReaction.waveRightWing ||
        _touchReaction == MayaTouchReaction.cameraSnap ||
        _touchReaction == MayaTouchReaction.fastFlick ||
        _touchReaction == MayaTouchReaction.morningStretch ||
        _touchReaction == MayaTouchReaction.newCardNod) {
      nextParts.add(MayaPartId.eyesHappy);
      nextParts.add(MayaPartId.beakOpen);
    } else {
      // Awake idle: crossfade eyesOpen <-> eyesClosed by opacity during blink,
      // and offset eyesOpen with gaze / glance (clamped inside the face).
      nextParts.add(MayaPartId.beakOpen);
      final eyeOffset = Offset(_lookX.value * 5.5, _lookY.value * 3.5);
      final openOpacity = (1.0 - _blinkProgress).clamp(0.0, 1.0);
      final closedOpacity = _blinkProgress.clamp(0.0, 1.0);
      if (openOpacity > 0) {
        nextParts.add(MayaPartId.eyesOpen);
        if (eyeOffset != Offset.zero || openOpacity < 1.0) {
          transforms[MayaPartId.eyesOpen] = MayaPartTransform(
            offset: eyeOffset,
            opacity: openOpacity,
          );
        }
      }
      if (closedOpacity > 0) {
        nextParts.add(MayaPartId.eyesClosed);
        if (eyeOffset != Offset.zero || closedOpacity < 1.0) {
          transforms[MayaPartId.eyesClosed] = MayaPartTransform(
            offset: eyeOffset,
            opacity: closedOpacity,
          );
        }
      }
    }

    // Compose non-identity transforms.
    void put(MayaPartId id, MayaPartTransform t) {
      if (t != MayaPartTransform.rest) transforms[id] = t;
    }

    put(
      MayaPartId.body,
      MayaPartTransform(
        angle: bodyAngle,
        offset: Offset(bodyX, bodyY),
        scale: (bodyScaleX + bodyScaleY) * 0.5,
        scaleX: (bodyScaleX - bodyScaleY).abs() > 1e-5 ? bodyScaleX : null,
        scaleY: (bodyScaleX - bodyScaleY).abs() > 1e-5 ? bodyScaleY : null,
      ),
    );
    if ((bellyExtraScale - 1.0).abs() > 1e-5) {
      final delta = bellyExtraScale - 1.0;
      put(MayaPartId.belly, MayaPartTransform(scale: bellyExtraScale));
      put(
        MayaPartId.bellyW,
        MayaPartTransform(offset: _bellyWDelta * delta, scale: bellyExtraScale),
      );
    }
    put(
      MayaPartId.head,
      MayaPartTransform(
        angle: _headAngleSpring.value,
        offset: Offset(targetHeadOffset.dx, _headYSpring.value),
      ),
    );
    put(
      MayaPartId.leftWing,
      MayaPartTransform(angle: _leftWingSpring.value + leftWingBeat),
    );
    put(
      MayaPartId.rightWing,
      MayaPartTransform(angle: _rightWingSpring.value + rightWingBeat),
    );
    put(MayaPartId.tail, MayaPartTransform(angle: tailAngle));
    put(MayaPartId.leftFoot, MayaPartTransform(angle: leftFootAngle));
    put(MayaPartId.rightFoot, MayaPartTransform(angle: rightFootAngle));
    if (cameraOffset != Offset.zero || cameraAngle != 0) {
      put(
        MayaPartId.camera,
        MayaPartTransform(angle: cameraAngle, offset: cameraOffset),
      );
    }
    if (binocularsOffset != Offset.zero || binocularsAngle != 0) {
      put(
        MayaPartId.propBinoculars,
        MayaPartTransform(angle: binocularsAngle, offset: binocularsOffset),
      );
    }
    if (cheeksOpacity < 1.0 || cheeksScale != 1.0) {
      put(
        MayaPartId.cheeks,
        MayaPartTransform(scale: cheeksScale, opacity: cheeksOpacity),
      );
    }

    _parts = nextParts;
    _rigPose = transforms.isEmpty ? MayaRigPose.rest : MayaRigPose(transforms);
  }
}
