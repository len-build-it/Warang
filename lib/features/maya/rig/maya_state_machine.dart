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
      _ambient != _AmbientEvent.preen;

  void _stepReaction(double dt) {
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

    // 1. BodyPose layer: breathing + active pose reactions.
    var bodyScale = 1.0 + 0.015 * _breathValue;
    var bodyY = -1.8 * _breathValue;
    var bodyAngle = 0.0;
    var bellyExtraScale = 1.0 + 0.008 * _breathValue;

    var targetHeadAngle = _lookX.value * 0.06;
    var targetHeadOffset = Offset(_lookX.value * 1.5, _lookY.value * 1.0);
    var targetLeftWing = 0.0;
    var targetRightWing = 0.0;
    var tailAngle = 0.0;
    var rightFootAngle = 0.0;
    var cheeksOpacity = 1.0;

    // Reaction contributions.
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
      case MayaPose.cheer:
        final arc = math.sin(reactionT * math.pi);
        bodyY -= 32.0 * amplitude * arc;
        final flap = math.sin(reactionT * math.pi * 4);
        targetLeftWing -= 0.28 * amplitude * flap.abs();
        targetRightWing += 0.34 * amplitude * flap;
      case MayaPose.dizzy:
        final decay = 1.0 - reactionT;
        targetHeadAngle +=
            0.22 * amplitude * math.sin(reactionT * math.pi * 6) * decay;
        bodyAngle +=
            0.08 * amplitude * math.sin(reactionT * math.pi * 4) * decay;
      case MayaPose.puffed:
      case null:
      default:
        break;
    }

    // Continuous puffed spring (smoothly puffs up and settles on release).
    final puff = _puffSpring.value;
    if (puff.abs() > 1e-4) {
      bodyScale += 0.10 * puff;
      bellyExtraScale += 0.04 * puff;
      targetLeftWing -= 0.14 * puff;
      targetRightWing += 0.14 * puff;
    }

    // Base pose subtle life.
    if (_reaction == null) {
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
        bodyScale += 0.02 * env;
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

    // Eye & beak selection.
    if (pose == MayaPose.binoculars) {
      nextParts.add(MayaPartId.beakClosed);
    } else if (pose == MayaPose.dizzy) {
      nextParts.add(MayaPartId.eyesSwirl);
      nextParts.add(MayaPartId.beakOpen);
    } else if (pose == MayaPose.sleepy) {
      nextParts.add(MayaPartId.eyesClosed);
      nextParts.add(MayaPartId.beakClosed);
    } else if (_ambient == _AmbientEvent.preen) {
      nextParts.add(MayaPartId.eyesClosed);
      nextParts.add(MayaPartId.beakClosed);
    } else if (pose == MayaPose.hop || pose == MayaPose.cheer) {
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
        offset: Offset(0, bodyY),
        scale: bodyScale,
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
    put(MayaPartId.leftWing, MayaPartTransform(angle: _leftWingSpring.value));
    put(MayaPartId.rightWing, MayaPartTransform(angle: _rightWingSpring.value));
    put(MayaPartId.tail, MayaPartTransform(angle: tailAngle));
    put(MayaPartId.rightFoot, MayaPartTransform(angle: rightFootAngle));
    if (cheeksOpacity < 1.0) {
      put(MayaPartId.cheeks, MayaPartTransform(opacity: cheeksOpacity));
    }

    _parts = nextParts;
    _rigPose = transforms.isEmpty ? MayaRigPose.rest : MayaRigPose(transforms);
  }
}
