// The showcase stage for Warang ads: the real app inside a 3D phone, on a
// warm gradient stage, with short Bagel Fat One phrases and clay confetti
// bursts. Every colour, radius, font, and spring comes from the app's theme.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:warang/app/theme/clay.dart';
import 'package:warang/app/theme/motion.dart';
import 'package:warang/app/theme/palette.dart';
import 'package:warang/app/theme/tokens.dart';

/// The showcase canvas: 540x960 logical, drawn at 2x to 1080x1920.
const showcaseStage = Size(540, 960);
const showcasePixelRatio = 2.0;

/// The phone's screen, in the app's own logical pixels (an iPhone 14 size).
const phoneScreen = Size(390, 844);
const phoneSafeArea = EdgeInsets.only(top: 54, bottom: 34);

/// The phone body around the screen.
const _bezel = 11.0;
const _bodyRadius = 58.0;
const _screenRadius = _bodyRadius - _bezel;
const _bodyThickness = 16.0;

/// The phone's place on the stage: where its centre sits, how big it is,
/// and how it is turned, in radians.
@immutable
class PhonePose {
  const PhonePose({
    this.center = const Offset(0, 0),
    this.scale = 1,
    this.tiltX = 0,
    this.tiltY = 0,
    this.roll = 0,
  });

  /// Offset of the phone's centre from the stage's centre.
  final Offset center;
  final double scale;

  /// Turn about the horizontal axis; positive leans the top away.
  final double tiltX;

  /// Turn about the vertical axis; positive turns the right edge away.
  final double tiltY;

  /// Turn in the screen plane.
  final double roll;

  static PhonePose lerp(PhonePose a, PhonePose b, double t) => PhonePose(
    center: Offset.lerp(a.center, b.center, t)!,
    scale: a.scale + (b.scale - a.scale) * t,
    tiltX: a.tiltX + (b.tiltX - a.tiltX) * t,
    tiltY: a.tiltY + (b.tiltY - a.tiltY) * t,
    roll: a.roll + (b.roll - a.roll) * t,
  );
}

double degrees(double value) => value * math.pi / 180;

/// One camera move: from the pose before it to [pose], starting at [time],
/// on one of the app's springs.
class PoseMove {
  const PoseMove(this.time, this.pose, {this.spring = WarangMotion.sheet});
  final double time;
  final PhonePose pose;
  final WarangSpring spring;
}

/// The phone's pose over the film: each move springs from wherever the
/// previous one had got to.
class PoseTrack {
  PoseTrack(this.start, this.moves);
  final PhonePose start;
  final List<PoseMove> moves;

  PhonePose at(double t) {
    var pose = start;
    for (final move in moves) {
      if (t < move.time) break;
      final progress = move.spring.simulate(0, 1).x(t - move.time);
      pose = PhonePose.lerp(pose, move.pose, progress);
    }
    return pose;
  }
}

// ------------------------------------------------------------ stage

/// A stage colour: the ground, the glow behind the phone, and the ink for
/// phrases drawn on it.
@immutable
class StageLook {
  const StageLook({
    required this.inner,
    required this.outer,
    required this.glow,
    required this.ink,
    required this.brightness,
  });

  final Color inner;
  final Color outer;
  final Color glow;
  final Color ink;
  final Brightness brightness;

  /// Dark clay night: the app's dark ground with an amber glow.
  static final night = StageLook(
    inner: WarangColors.darkSurfaceRaised,
    outer: WarangColors.darkGround,
    glow: WarangKeepsake.amber.fill.withValues(alpha: .22),
    ink: WarangColors.darkInk,
    brightness: Brightness.dark,
  );

  /// The app's light ground, warmed by a keepsake [tone].
  static StageLook day(KeepsakeTone tone) => StageLook(
    inner: WarangColors.lightSurface,
    outer: WarangColors.lightGround,
    glow: tone.lightTint,
    ink: WarangColors.lightInk,
    brightness: Brightness.light,
  );
}

class _StageFill extends StatelessWidget {
  const _StageFill(this.look);
  final StageLook look;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: const Alignment(0, -.1),
        radius: 1.05,
        colors: [look.inner, look.outer],
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, .25),
          radius: .75,
          colors: [look.glow, look.glow.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

/// One change of stage colour: a circle of [look] grows from [origin].
class StageCut {
  const StageCut(this.time, this.look, {this.origin = const Offset(0, 80)});
  final double time;
  final StageLook look;

  /// The circle's centre, from the stage's centre.
  final Offset origin;
}

/// The stage behind the phone, changing colour at each [StageCut].
class StageBackdrop extends StatelessWidget {
  const StageBackdrop({
    super.key,
    required this.t,
    required this.first,
    required this.cuts,
  });

  final double t;
  final StageLook first;
  final List<StageCut> cuts;

  @override
  Widget build(BuildContext context) {
    final layers = <Widget>[_StageFill(first)];
    for (final cut in cuts) {
      if (t < cut.time) break;
      final progress = WarangMotion.sheet.simulate(0, 1).x(t - cut.time);
      final reach = showcaseStage.longestSide * 1.25;
      final center = showcaseStage.center(cut.origin);
      layers.add(
        ClipPath(
          clipper: _CircleClipper(center, reach * progress.clamp(0.0, 1.0)),
          child: _StageFill(cut.look),
        ),
      );
    }
    return Stack(fit: StackFit.expand, children: layers);
  }
}

class _CircleClipper extends CustomClipper<Path> {
  _CircleClipper(this.center, this.radius);
  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) =>
      Path()..addOval(Rect.fromCircle(center: center, radius: radius));

  @override
  bool shouldReclip(_CircleClipper old) =>
      old.center != center || old.radius != radius;
}

/// The look of the stage at [t].
StageLook stageLookAt(double t, StageLook first, List<StageCut> cuts) {
  var look = first;
  for (final cut in cuts) {
    if (t >= cut.time + .2) look = cut.look;
  }
  return look;
}

// ------------------------------------------------------------ phone

/// The real app, in a phone body, posed in 3D on the stage.
class ShowcasePhone extends StatelessWidget {
  const ShowcasePhone({super.key, required this.pose, required this.app});

  final PhonePose pose;

  /// The app, laid out at [phoneScreen] in its own logical pixels.
  final Widget app;

  /// The phone's size at scale 1.
  static const bodySize = Size(
    (390 + 2 * _bezel) * .74,
    (844 + 2 * _bezel) * .74,
  );

  @override
  Widget build(BuildContext context) {
    final matrix = Matrix4.identity()
      ..setEntry(3, 2, .0016)
      ..translateByDouble(pose.center.dx, pose.center.dy, 0, 1)
      ..rotateX(pose.tiltX)
      ..rotateY(pose.tiltY)
      ..rotateZ(pose.roll)
      ..scaleByDouble(pose.scale, pose.scale, pose.scale, 1);

    // The body's side, as slices stepping back behind the face.
    const slices = 8;
    Widget body(Color color) => DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(_bodyRadius * .74),
      ),
    );

    return Center(
      child: Transform(
        alignment: Alignment.center,
        transform: matrix,
        child: SizedBox.fromSize(
          size: bodySize,
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    for (var i = slices; i >= 1; i--)
                      Transform(
                        transform: Matrix4.translationValues(
                          0,
                          0,
                          _bodyThickness * .74 * i / slices,
                        ),
                        child: body(
                          Color.lerp(
                            const Color(0xFF3A3630),
                            const Color(0xFF1B1915),
                            i / slices,
                          )!,
                        ),
                      ),
                    // The face: a dark frame with a soft metal rim.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFF14120F),
                        borderRadius: BorderRadius.circular(_bodyRadius * .74),
                        border: Border.all(
                          color: const Color(0xFF5B564C),
                          width: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(_bezel * .74),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(_screenRadius * .74),
                  child: FittedBox(
                    child: SizedBox.fromSize(size: phoneScreen, child: app),
                  ),
                ),
              ),
              // The island and a faint glass sheen, above the app.
              IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 11 * .74 + 10),
                        child: Container(
                          width: 118 * .74,
                          height: 34 * .74,
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(_bezel * .74),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            _screenRadius * .74,
                          ),
                          gradient: LinearGradient(
                            begin: Alignment(-1 + pose.tiltY * 2, -1),
                            end: Alignment(.4 + pose.tiltY * 2, .3),
                            colors: [
                              Colors.white.withValues(alpha: 0),
                              Colors.white.withValues(alpha: .07),
                              Colors.white.withValues(alpha: 0),
                            ],
                            stops: const [.3, .5, .7],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The soft shadow the phone casts on the stage, drawn flat.
class PhoneShadow extends StatelessWidget {
  const PhoneShadow({super.key, required this.pose, required this.look});
  final PhonePose pose;
  final StageLook look;

  @override
  Widget build(BuildContext context) {
    final dark = look.brightness == Brightness.dark;
    final shadow = dark ? Colors.black : WarangColors.lightShadowTint;
    return Center(
      child: Transform.translate(
        offset:
            pose.center +
            Offset(
              -pose.tiltY * 60,
              ShowcasePhone.bodySize.height * .47 * pose.scale,
            ),
        // A soft oval: a round gradient stretched wide, so it stays soft
        // at any size.
        child: Transform.scale(
          scaleX: 5,
          child: SizedBox.square(
            dimension: ShowcasePhone.bodySize.width * .26 * pose.scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    shadow.withValues(alpha: dark ? .55 : .22),
                    shadow.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ phrases

/// A short phrase that builds word by word, each word popping in on the
/// app's `pop` spring. [highlight] marks words drawn on a keepsake chip.
class Phrase {
  const Phrase(
    this.text,
    this.start,
    this.end, {
    this.highlight = const {},
    this.tone = WarangKeepsake.amber,
    this.top = 118,
  });

  final String text;
  final double start;
  final double end;
  final Set<int> highlight;
  final KeepsakeTone tone;

  /// Distance from the stage's top to the phrase's top.
  final double top;

  static const wordStagger = .12;

  List<String> get words => text.split(' ');

  /// When the last word has landed and reading can begin.
  double get landed => start + (words.length - 1) * wordStagger + .3;
}

/// AD pacing for phrases: at most five words, and held at least 1.0 s
/// plus 0.3 s per word after the last word lands.
List<String> phraseProblems(List<Phrase> phrases) => [
  for (final phrase in phrases) ...[
    if (phrase.words.length > 5) '"${phrase.text}" has more than 5 words',
    if (phrase.end - phrase.landed < 1.0 + .3 * phrase.words.length)
      '"${phrase.text}" is not held long enough to read',
  ],
  for (var i = 0; i + 1 < phrases.length; i++)
    if (phrases[i + 1].start < phrases[i].end + .15)
      '"${phrases[i + 1].text}" starts before "${phrases[i].text}" leaves',
];

class PhraseView extends StatelessWidget {
  const PhraseView({
    super.key,
    required this.phrase,
    required this.t,
    required this.look,
  });

  final Phrase phrase;
  final double t;
  final StageLook look;

  @override
  Widget build(BuildContext context) {
    final fade = WarangMotion.fade.inMilliseconds / 1000;
    final leave = (1 - (t - phrase.end) / fade).clamp(0.0, 1.0);
    final words = phrase.words;
    return Positioned(
      left: 20,
      right: 20,
      top: phrase.top,
      child: Opacity(
        opacity: leave,
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            for (var i = 0; i < words.length; i++)
              _Word(
                word: words[i],
                age: t - phrase.start - i * Phrase.wordStagger,
                look: look,
                tone: phrase.highlight.contains(i) ? phrase.tone : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _Word extends StatelessWidget {
  const _Word({
    required this.word,
    required this.age,
    required this.look,
    this.tone,
  });

  final String word;
  final double age;
  final StageLook look;
  final KeepsakeTone? tone;

  @override
  Widget build(BuildContext context) {
    final pop = age <= 0 ? 0.0 : WarangMotion.pop.simulate(0, 1).x(age);
    final style = WarangType.displayL.copyWith(
      fontSize: 46,
      height: 1.1,
      color: tone == null ? look.ink : WarangColors.accentInk,
    );
    Widget child = Text(word, style: style);
    if (tone != null) {
      child = ClaySurface(
        depth: ClayDepth.clay2,
        tone: tone,
        borderRadius: BorderRadius.circular(WarangRadius.control),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
          child: child,
        ),
      );
    }
    return Opacity(
      opacity: pop.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - pop)),
        child: Transform.scale(scale: .7 + .3 * pop, child: child),
      ),
    );
  }
}

// ------------------------------------------------------------ bursts

/// A burst of clay confetti at [time], from [origin] (from the stage's
/// centre), in the keepsake [tones].
class Burst {
  const Burst(
    this.time,
    this.origin, {
    this.tones = WarangKeepsake.all,
    this.count = 34,
    this.seed = 1,
  });

  final double time;
  final Offset origin;
  final List<KeepsakeTone> tones;
  final int count;
  final int seed;

  /// Gone well before the next phrase, so only one thing moves at a time.
  static const life = 1.0;
}

enum _Bit { ball, tile, ring, pin }

class BurstView extends StatelessWidget {
  const BurstView({super.key, required this.burst, required this.t});
  final Burst burst;
  final double t;

  @override
  Widget build(BuildContext context) {
    final age = t - burst.time;
    if (age < 0 || age > Burst.life) return const SizedBox.shrink();
    final random = math.Random(burst.seed);
    final origin = showcaseStage.center(burst.origin);
    final bits = <Widget>[];
    for (var i = 0; i < burst.count; i++) {
      // Mostly upward and outward, like clay flicked off a table.
      final angle = -math.pi / 2 + (random.nextDouble() - .5) * math.pi * 1.5;
      final speed = 520 + random.nextDouble() * 640;
      final size = 12 + random.nextDouble() * 16;
      final spin = (random.nextDouble() - .5) * 8;
      final tone = burst.tones[i % burst.tones.length];
      final bit = _Bit.values[random.nextInt(_Bit.values.length)];
      final delay = random.nextDouble() * .08;
      final a = (age - delay).clamp(0.0, Burst.life);
      // Air drag slows the flight; gravity pulls the bits down after.
      const drag = 2.6;
      final travel = speed * (1 - math.exp(-drag * a)) / drag;
      final position =
          origin +
          Offset(math.cos(angle), math.sin(angle)) * travel +
          Offset(0, 260 * a * a);
      final pop = WarangMotion.pop.simulate(0, 1).x(a);
      final fade = (1 - ((a - Burst.life * .6) / (Burst.life * .4))).clamp(
        0.0,
        1.0,
      );
      bits.add(
        Positioned(
          left: position.dx - size / 2,
          top: position.dy - size / 2,
          child: Opacity(
            opacity: fade,
            child: Transform.rotate(
              angle: spin * a,
              child: Transform.scale(
                scale: pop.clamp(0.0, 1.2),
                child: _ClayBit(bit: bit, tone: tone, size: size),
              ),
            ),
          ),
        ),
      );
    }
    return Stack(clipBehavior: Clip.none, children: bits);
  }
}

class _ClayBit extends StatelessWidget {
  const _ClayBit({required this.bit, required this.tone, required this.size});
  final _Bit bit;
  final KeepsakeTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final clay = RadialGradient(
      center: const Alignment(-.45, -.5),
      radius: .95,
      colors: [
        Color.alphaBlend(tone.clayHighlight, tone.fill),
        tone.fill,
        Color.alphaBlend(tone.clayShade, tone.fill),
      ],
      stops: const [0, .55, 1],
    );
    final shadow = [
      BoxShadow(
        color: tone.clayShadow,
        offset: const Offset(0, 3),
        blurRadius: 6,
      ),
    ];
    return switch (bit) {
      _Bit.ball => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: clay,
          boxShadow: shadow,
        ),
      ),
      _Bit.tile => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .28),
          gradient: clay,
          boxShadow: shadow,
        ),
      ),
      _Bit.ring => Container(
        width: size * 1.15,
        height: size * 1.15,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: tone.fill, width: size * .26),
          boxShadow: shadow,
        ),
      ),
      _Bit.pin => SizedBox(
        width: size,
        height: size * 1.3,
        child: CustomPaint(painter: _PinPainter(tone)),
      ),
    };
  }
}

/// A map pin: a ball with a point, the shape of Warang's photo pins.
class _PinPainter extends CustomPainter {
  _PinPainter(this.tone);
  final KeepsakeTone tone;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final path = Path()
      ..moveTo(r, size.height)
      ..quadraticBezierTo(r * .15, size.height * .62, 0, r)
      ..arcToPoint(Offset(size.width, r), radius: Radius.circular(r))
      ..quadraticBezierTo(r * 1.85, size.height * .62, r, size.height)
      ..close();
    canvas.drawShadow(path, tone.clayShadow, 3, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.4, -.6),
          radius: 1,
          colors: [
            Color.alphaBlend(tone.clayHighlight, tone.fill),
            tone.fill,
            Color.alphaBlend(tone.clayShade, tone.fill),
          ],
          stops: const [0, .5, 1],
        ).createShader(Offset.zero & size),
    );
    canvas.drawCircle(
      Offset(r, r),
      r * .38,
      Paint()..color = WarangColors.lightSurface,
    );
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.tone != tone;
}
