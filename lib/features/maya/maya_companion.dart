import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../app/theme/components.dart';
import '../../core/models.dart';
import 'rig/maya_gaze.dart';
import 'rig/maya_painter.dart';
import 'rig/maya_paths.g.dart';
import 'rig/maya_rig.dart';
import 'rig/maya_state_machine.dart';
import 'rig/maya_zone.dart';

/// The maya's poses (M3, M4). None is sad, lonely, or waiting (M5, REQ-019).
enum MayaPose {
  idle,
  hop,
  dizzy,
  puffed,
  sleepy,
  packedBag,
  postcard,
  binoculars,
  footTap,
  cheer,
  sitting,
}

/// The places the maya may appear (M2). The map, capture, and the moment
/// card are deliberately absent.
enum MayaPlace {
  firstRun,
  shelf,
  emptyShelf,
  search,
  trip,
  news,
  milestone,
  settings,
  about,
  tour,
}

/// The maya's pose from what is already on the phone (M4); [fallback] when
/// nothing applies.
MayaPose contextPose({
  required DateTime now,
  required Iterable<Trip> trips,
  required Iterable<Moment> moments,
  MayaPose fallback = MayaPose.idle,
}) {
  if (now.hour >= 23 || now.hour < 5) return MayaPose.sleepy;
  final today = DateTime(now.year, now.month, now.day);
  DateTime day(DateTime value) => DateTime(value.year, value.month, value.day);
  for (final trip in trips) {
    final start = trip.startDate;
    if (!trip.isEveryday && start != null && day(start) == today) {
      return MayaPose.packedBag;
    }
  }
  for (final trip in trips) {
    final end = trip.endDate;
    if (!trip.isEveryday &&
        end != null &&
        day(end).isBefore(today) &&
        moments.any((moment) => moment.tripId == trip.id)) {
      return MayaPose.postcard;
    }
  }
  return fallback;
}

/// The bundled lines, by place, from `assets/data/maya_lines.json`.
abstract final class MayaLines {
  static Future<Map<String, List<String>>>? _lines;

  static Future<Map<String, List<String>>> load(AssetBundle bundle) =>
      _lines ??= bundle
          .loadString('assets/data/maya_lines.json')
          .then((raw) {
            final decoded = jsonDecode(raw);
            if (decoded is! Map<String, Object?>) {
              return const <String, List<String>>{};
            }
            return <String, List<String>>{
              for (final entry in decoded.entries)
                if (entry.value case final List<Object?> items)
                  entry.key: [
                    for (final item in items)
                      if (item is String) item,
                  ],
            };
          })
          .catchError((Object error, StackTrace stackTrace) {
            _lines = null;
            Error.throwWithStackTrace(error, stackTrace);
          });

  @visibleForTesting
  static void reset() => _lines = null;
}

/// The maya, a companion that reacts to touch (C14, M3):
///
/// - a tap makes it hop and say a short line for its place;
/// - three taps within two seconds make it dizzy;
/// - a long press puffs its feathers until release;
/// - a drag moves it up to 24 with resistance, then it springs back.
///
/// A reaction repeated more than five times in a minute plays calmer. Under
/// reduced motion every reaction is only a pose change. Every action in the
/// app works without touching it (M5).
class MayaCompanion extends StatefulWidget {
  const MayaCompanion({
    super.key,
    required this.size,
    required this.place,
    this.pose = MayaPose.idle,
    this.float = false,
    this.lookToward = false,
    this.gazeTarget,
    this.searching,
  });

  final double size;
  final MayaPlace place;

  /// The resting pose, before any reaction.
  final MayaPose pose;

  /// A 2 px idle float, for the one idle loop a screen may have (V6).
  final bool float;

  /// Turns the head toward the name field on first run (S1).
  final bool lookToward;

  /// Optional global screen position for Gala's eyes to follow (FEAT-006
  /// REQ-003), such as the name caret on first run or a FEAT-007 tour target.
  final ValueListenable<Offset?>? gazeTarget;

  /// Optional listenable for Search: while true, Gala sweeps its binoculars
  /// left and right; when it turns false, Gala lowers them (FEAT-006 I2).
  final ValueListenable<bool>? searching;

  @override
  State<MayaCompanion> createState() => MayaCompanionState();
}

enum _PanMode { undecided, stroke, drag }

class MayaCompanionState extends State<MayaCompanion>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// The clock that taps and repeats are timed by; tests replace it.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// Optional random source for deterministic idle tests.
  @visibleForTesting
  static math.Random Function()? randomFactory;

  /// Tracks the calendar day of the one-per-day morning stretch (I4).
  static String? _lastMorningStretchDay;

  @visibleForTesting
  static void resetMorningStretch() => _lastMorningStretchDay = null;

  late final MayaStateMachine _machine = MayaStateMachine(
    basePose: widget.pose,
    random: randomFactory?.call(),
    lookToward: widget.lookToward,
  );
  late final MayaGaze _gaze = MayaGaze(
    eyeOrigin: _resolveEyeOrigin,
    isActive: _isGazeActive,
    onLookChanged: _machine.setExternalLook,
    onScreenTouch: _machine.notifyTouch,
    target: widget.gazeTarget,
  );
  late final Ticker _ticker = createTicker(_onTick);
  final GlobalKey _figureKey = GlobalKey();

  Duration? _lastTick;
  bool _appPaused = false;
  bool _reduced = false;
  bool _tickerEnabled = true;
  bool _routeCurrent = true;

  MayaPose? _reaction;
  MayaZone? _lastTappedZone;
  final _taps = <DateTime>[];
  final _recent = <(Object, DateTime)>[];
  bool _calm = false;
  Offset _offset = Offset.zero;
  Offset _dragFrom = Offset.zero;
  SpringSimulation? _dragSim;
  double _dragElapsed = 0;
  bool _dragSquashOnLand = false;
  _PanMode _panMode = _PanMode.undecided;
  Duration? _panLastTimestamp;
  double _panDistance = 0;
  double _strokeDistanceSinceTick = 0;
  int _strokeTicks = 0;
  String? _line;
  int _lineCount = 0;
  String? _lastLine;
  Timer? _settle;

  /// The pose on show: a reaction while it plays, else the resting pose.
  MayaPose get pose => _reaction ?? widget.pose;

  /// The live layered state machine driving Gala's rig.
  MayaStateMachine get stateMachine => _machine;

  /// Active touch-zone or gesture reaction.
  MayaTouchReaction get touchReaction => _machine.touchReaction;

  /// Most recently tapped zone (or `null` for whole-body / small size).
  MayaZone? get lastTappedZone => _lastTappedZone;

  /// Current eased gaze vector in `[-1, 1]` on each axis.
  Offset get gaze => _machine.look;

  /// Whether the single animation ticker is currently running.
  bool get isTicking => _ticker.isActive;

  Offset? _resolveEyeOrigin() {
    final box = _figureKey.currentContext?.findRenderObject();
    return box is RenderBox ? MayaGaze.eyeOriginFor(box) : null;
  }

  bool _isGazeActive() =>
      mounted && _tickerEnabled && !_appPaused && !_reduced && _routeCurrent;

  bool _morningChecked = false;

  void _onSearchingChanged() {
    if (!mounted) return;
    _machine.setSearching(widget.searching?.value ?? false);
  }

  void _maybeMorningStretch() {
    if (_morningChecked || _reduced || !_tickerEnabled || !_routeCurrent) {
      return;
    }
    _morningChecked = true;
    if (widget.pose == MayaPose.sleepy ||
        widget.pose == MayaPose.cheer ||
        widget.pose == MayaPose.binoculars) {
      return;
    }
    final now = clock();
    if (now.hour < 5 || now.hour >= 9) return;
    final dayKey = '${now.year}-${now.month}-${now.day}';
    if (_lastMorningStretchDay == dayKey) return;
    _lastMorningStretchDay = dayKey;
    _machine.triggerMorningStretch();
  }

  /// Shows [text] in Gala's speech bubble, optionally hopping happily (I2, I4).
  void say(String text, {bool hop = false}) {
    if (!mounted) return;
    if (hop) _play(MayaPose.hop);
    _showBubble(text);
  }

  /// Leans and flaps once to keep balance while the Trips shelf scrolls (I2).
  void balanceOnScroll(double scrollDelta) {
    if (!mounted || _reduced) return;
    _machine.triggerBalanceLean(scrollDelta);
  }

  /// Looks at a newly added trip card and nods (I2).
  void nodTowardCard() {
    if (!mounted || _reduced) return;
    _machine.triggerNewCardNod();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.searching?.addListener(_onSearchingChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _gaze.refresh();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = WarangMotion.reduced(context);
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _machine.reducedMotion = _reduced;
    if (widget.searching != null) {
      _machine.setSearching(widget.searching!.value);
    }
    if (_reduced || !_tickerEnabled || !_routeCurrent) {
      _gaze.clearPointer();
    } else {
      _gaze.refresh();
      _maybeMorningStretch();
    }
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant MayaCompanion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose) {
      _machine.basePose = widget.pose;
    }
    if (oldWidget.lookToward != widget.lookToward) {
      _machine.lookToward = widget.lookToward;
    }
    if (oldWidget.gazeTarget != widget.gazeTarget) {
      _gaze.target = widget.gazeTarget;
    }
    if (oldWidget.searching != widget.searching) {
      oldWidget.searching?.removeListener(_onSearchingChanged);
      widget.searching?.addListener(_onSearchingChanged);
      _machine.setSearching(widget.searching?.value ?? false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final paused = state != AppLifecycleState.resumed;
    if (_appPaused == paused) return;
    _appPaused = paused;
    if (paused) _gaze.clearPointer();
    _syncTicker();
  }

  void _syncTicker() {
    final active = _tickerEnabled && !_appPaused && !_reduced;
    if (active) {
      if (!_ticker.isActive) {
        _lastTick = null;
        _ticker.start();
      }
    } else {
      if (_ticker.isActive) {
        _ticker.stop();
      }
      _lastTick = null;
    }
  }

  void _onTick(Duration elapsed) {
    final previous = _lastTick;
    _lastTick = elapsed;
    final delta = previous == null ? Duration.zero : elapsed - previous;
    if (_gaze.activeGlobalTarget != null) {
      _gaze.refresh();
    }
    if (delta > Duration.zero) {
      _machine.advance(delta);
      if (_dragSim case final sim?) {
        _dragElapsed += delta.inMicroseconds / 1e6;
        if (sim.isDone(_dragElapsed)) {
          _dragSim = null;
          if (_dragSquashOnLand) {
            _dragSquashOnLand = false;
            _machine.triggerLandingSquash();
          }
          if (_offset != Offset.zero) {
            setState(() => _offset = Offset.zero);
          }
        } else {
          final next = _dragFrom * sim.x(_dragElapsed);
          if (next != _offset) {
            setState(() => _offset = next);
          }
        }
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.searching?.removeListener(_onSearchingChanged);
    _settle?.cancel();
    _gaze.dispose();
    _ticker.dispose();
    _machine.dispose();
    super.dispose();
  }

  bool _recordRecent(Object key) {
    final now = clock();
    _recent
      ..removeWhere((entry) => now.difference(entry.$2).inSeconds >= 60)
      ..add((key, now));
    return _recent.where((entry) => entry.$1 == key).length > 5;
  }

  /// Plays [reaction] for a moment, then returns to the resting pose.
  void _play(MayaPose reaction, {Duration hold = Duration.zero}) {
    _calm = _recordRecent(reaction);
    setState(() => _reaction = reaction);
    const reactDuration = Duration(milliseconds: 520);
    _machine.startReaction(
      reaction,
      calm: _calm,
      duration: reactDuration,
      hold: hold,
    );
    _settle?.cancel();
    _settle = Timer(reactDuration + hold, () {
      if (mounted && _reaction == reaction) {
        setState(() => _reaction = null);
        _machine.clearReaction(reaction);
      }
    });
  }

  void _playTouch(MayaTouchReaction reaction) {
    _calm = _recordRecent(reaction);
    setState(() => _reaction = null);
    _settle?.cancel();
    _machine.startTouchReaction(reaction, calm: _calm);
    if (_reduced) {
      // Under reduced motion no ticker runs, so clear via timer.
      _settle = Timer(const Duration(milliseconds: 600), () {
        if (mounted) _machine.clearTouchReaction(reaction);
      });
    }
  }

  void _showBubble(String line) {
    setState(() {
      _line = line;
      _lastLine = line;
      _lineCount++;
    });
  }

  Future<void> _onTapUp(TapUpDetails details) async {
    final now = clock();
    _taps
      ..removeWhere((tap) => now.difference(tap).inMilliseconds > 2000)
      ..add(now);
    if (_taps.length >= 3) {
      WarangHaptic.light.play();
      _taps.clear();
      _lastTappedZone = null;
      _play(MayaPose.dizzy, hold: const Duration(milliseconds: 400));
      return;
    }

    final settled = pose == MayaPose.sitting || pose == MayaPose.sleepy;
    final topPad = settled ? widget.size * 0.06 : 0.0;
    final zone = MayaZone.hitTest(
      localPosition: details.localPosition - Offset(0, topPad),
      size: Size.square(widget.size),
      parts: _machine.parts,
      pose: _machine.rigPose,
    );
    _lastTappedZone = zone;

    switch (zone) {
      case MayaZone.camera:
        WarangHaptic.medium.play();
        _playTouch(MayaTouchReaction.cameraSnap);
        if (!_calm) _showBubble('Got you!');
        return;
      case MayaZone.belly:
        WarangHaptic.light.play();
        _playTouch(MayaTouchReaction.bellyGiggle);
        return;
      case MayaZone.leftWing:
        WarangHaptic.light.play();
        _playTouch(MayaTouchReaction.waveLeftWing);
        return;
      case MayaZone.rightWing:
        WarangHaptic.light.play();
        _playTouch(MayaTouchReaction.waveRightWing);
        return;
      case MayaZone.head:
      case null:
        WarangHaptic.light.play();
        _play(MayaPose.hop);
        if (_calm) return;
        final lines = (await MayaLines.load(
          DefaultAssetBundle.of(context),
        ))[widget.place.name];
        if (!mounted || lines == null || lines.isEmpty) return;
        // Never the same line twice in a row.
        final choices = lines.where((line) => line != _lastLine).toList();
        final line =
            (choices.isEmpty ? lines : choices)[math.Random().nextInt(
              choices.isEmpty ? lines.length : choices.length,
            )];
        _showBubble(line);
    }
  }

  void _onLongPressStart(LongPressStartDetails _) {
    WarangHaptic.selection.play();
    _settle?.cancel();
    setState(() => _reaction = MayaPose.puffed);
    _machine.startReaction(MayaPose.puffed, held: true);
  }

  void _onLongPressEnd(LongPressEndDetails _) {
    setState(() => _reaction = null);
    _machine.endHeldReaction();
  }

  bool _insideBox(Offset local) =>
      local.dx >= -12 &&
      local.dx <= widget.size + 12 &&
      local.dy >= -12 &&
      local.dy <= widget.size + 12;

  void _onDragStart(DragStartDetails details) {
    _dragSim = null;
    _dragSquashOnLand = false;
    _machine.notifyTouch();
    _panLastTimestamp = details.sourceTimeStamp;
    _panDistance = 0;
    _strokeDistanceSinceTick = 0;
    _strokeTicks = 0;
    final canStroke =
        !_reduced &&
        widget.size >= MayaZone.minZoneSize &&
        _insideBox(details.localPosition);
    _panMode = canStroke ? _PanMode.undecided : _PanMode.drag;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _dragSim = null;
    _machine.notifyTouch();

    final stepDist = details.delta.distance;
    double speed = 0;
    final ts = details.sourceTimeStamp;
    if (ts != null && _panLastTimestamp != null) {
      final dtSec = (ts - _panLastTimestamp!).inMicroseconds / 1e6;
      if (dtSec > 0) speed = stepDist / dtSec;
    }
    _panLastTimestamp = ts;

    final inBox = _insideBox(details.localPosition);
    if (_panMode == _PanMode.undecided) {
      if (!inBox || speed > 280.0) {
        _panMode = _PanMode.drag;
      } else {
        _panDistance += stepDist;
        if (_panDistance >= 12.0) {
          _panMode = _PanMode.stroke;
          _strokeTicks = 1;
          _strokeDistanceSinceTick = 0;
          WarangHaptic.selection.play();
          _machine.startTouchReaction(MayaTouchReaction.slowStroke, held: true);
        }
        return;
      }
    }

    if (_panMode == _PanMode.stroke) {
      if (!inBox || speed > 420.0) {
        _machine.endSlowStroke();
        _panMode = _PanMode.drag;
      } else {
        _strokeDistanceSinceTick += stepDist;
        if (_strokeTicks < 3 && _strokeDistanceSinceTick >= 22.0) {
          _strokeTicks++;
          _strokeDistanceSinceTick = 0;
          WarangHaptic.selection.play();
        }
        return;
      }
    }

    // Drag mode: wings flap while held, half-speed resistance capped at 24.
    if (!_reduced) _machine.setDragging(true);
    final next = _offset + details.delta * .5;
    final length = next.distance;
    setState(() => _offset = length > 24 ? next * (24 / length) : next);
  }

  void _onDragEnd(DragEndDetails details) {
    if (_panMode == _PanMode.stroke) {
      _panMode = _PanMode.undecided;
      _machine.endSlowStroke();
      return;
    }
    _panMode = _PanMode.undecided;
    _machine.setDragging(false);

    final velocity = details.velocity.pixelsPerSecond;
    final isFastFlick =
        !_reduced &&
        widget.size >= MayaZone.minZoneSize &&
        velocity.distance >= 750.0;
    if (isFastFlick) {
      _machine.startTouchReaction(
        MayaTouchReaction.fastFlick,
        flickDirection: velocity.dx >= 0 ? 1.0 : -1.0,
      );
    }

    final from = _offset;
    if (_reduced || from == Offset.zero) {
      if (_offset != Offset.zero) setState(() => _offset = Offset.zero);
      return;
    }
    _dragFrom = from;
    _dragElapsed = 0;
    _dragSquashOnLand = !isFastFlick;
    _dragSim = WarangMotion.release.simulate(1, 0);
  }

  /// Clears line [count] once its bubble fades, but never a newer line
  /// that arrived while it was fading.
  VoidCallback _hideLine(int count) => () {
    if (mounted && _lineCount == count) setState(() => _line = null);
  };

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final reduced = _reduced;
    Widget figure = reduced
        ? MayaFigure(key: _figureKey, pose: pose, size: size)
        : ListenableBuilder(
            listenable: _machine,
            builder: (context, _) {
              final flash = _machine.flashOpacity;
              final child = MayaFigure(
                key: _figureKey,
                pose: pose,
                size: size,
                rigPose: _machine.rigPose,
                parts: _machine.parts,
              );
              if (flash <= 0) return child;
              return Stack(
                alignment: Alignment.center,
                children: [
                  child,
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              Colors.white.withValues(alpha: flash),
                              Colors.white.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
    if (_offset != Offset.zero) {
      figure = Transform.translate(offset: _offset, child: figure);
    }
    return Semantics(
      label: 'Gala, the Warang maya',
      image: true,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: _onTapUp,
        onLongPressStart: _onLongPressStart,
        onLongPressEnd: _onLongPressEnd,
        onPanStart: _onDragStart,
        onPanUpdate: _onDragUpdate,
        onPanEnd: _onDragEnd,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              RepaintBoundary(child: figure),
              if (_line != null)
                Positioned(
                  bottom: size + 4,
                  child: SizedBox(
                    width: math.max(size * 1.8, 180),
                    child: Center(
                      child: WarangSpeechBubble(
                        key: ValueKey(_lineCount),
                        text: _line!,
                        onHidden: _hideLine(_lineCount),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The maya drawn in one pose from its traced parts (FEAT-006 REQ-001).
/// A pose's prop is held or worn: the bag and the postcard take the
/// camera's place, the binoculars cover the eyes, and the hats sit on the
/// head.
class MayaFigure extends StatelessWidget {
  const MayaFigure({
    super.key,
    required this.pose,
    required this.size,
    this.rigPose = MayaRigPose.rest,
    this.parts,
  });

  final MayaPose pose;
  final double size;
  final MayaRigPose rigPose;
  final Set<MayaPartId>? parts;

  /// The parts on show in [pose], at rest.
  static Set<MayaPartId> partsFor(MayaPose pose) {
    final face = switch (pose) {
      MayaPose.sleepy => const [MayaPartId.eyesClosed, MayaPartId.beakClosed],
      MayaPose.dizzy => const [MayaPartId.eyesSwirl, MayaPartId.beakOpen],
      MayaPose.binoculars => const [MayaPartId.beakClosed],
      _ => const [MayaPartId.eyesHappy, MayaPartId.beakOpen],
    };
    final prop = switch (pose) {
      MayaPose.packedBag => MayaPartId.propBag,
      MayaPose.postcard => MayaPartId.propPostcard,
      MayaPose.binoculars => MayaPartId.propBinoculars,
      MayaPose.sleepy => MayaPartId.propNightcap,
      MayaPose.cheer => MayaPartId.propPartyHat,
      _ => null,
    };
    final holdsProp =
        prop == MayaPartId.propBag || prop == MayaPartId.propPostcard;
    return {
      MayaPartId.tail,
      if (!holdsProp) MayaPartId.camera,
      MayaPartId.leftWing,
      MayaPartId.body,
      MayaPartId.belly,
      MayaPartId.bellyW,
      MayaPartId.rightWing,
      MayaPartId.leftFoot,
      MayaPartId.rightFoot,
      MayaPartId.head,
      MayaPartId.cheeks,
      ...face,
      ?prop,
    };
  }

  @override
  Widget build(BuildContext context) {
    // Sitting and sleepy sit a little lower.
    final settled = pose == MayaPose.sitting || pose == MayaPose.sleepy;
    return SizedBox.square(
      dimension: size,
      child: Padding(
        padding: EdgeInsets.only(top: settled ? size * .06 : 0),
        child: MayaRig(parts: parts ?? partsFor(pose), pose: rigPose),
      ),
    );
  }
}

/// The maya's head for avatars (C3): a square around its face, drawn from
/// the same parts, with the camera left out.
class MayaHead extends StatelessWidget {
  const MayaHead({super.key, required this.size});

  final double size;

  static final Set<MayaPartId> _parts = MayaFigure.partsFor(MayaPose.idle)
    ..remove(MayaPartId.camera);

  /// A square around the whole head, with room above it and the shoulders
  /// below, so a round avatar is a portrait and never cuts the outline.
  static final Rect crop = () {
    final face = MayaPainter.boundsOf(const {
      MayaPartId.head,
      MayaPartId.cheeks,
      MayaPartId.eyesHappy,
      MayaPartId.beakOpen,
    });
    return Rect.fromCenter(
      center: face.center + Offset(0, face.height * .10),
      width: face.longestSide * 1.3,
      height: face.longestSide * 1.3,
    );
  }();

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: MayaPainter(parts: _parts, crop: crop),
    ),
  );
}
