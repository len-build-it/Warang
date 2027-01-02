// FEAT-003 C6 keepsakes. Each job has its own shape: earned badges are
// object-shaped stickers, places are postmarks, trips are tickets, News has
// postage, and counters are plain numbers.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'clay.dart';
import 'motion.dart';
import 'palette.dart';
import 'tokens.dart';

/// The paper that prints and postcards are made of. It stays light in dark
/// theme, so its ink never changes.
abstract final class WarangPaper {
  static const light = Color(0xFFFFFDF6);

  /// Slightly dimmed, so a print does not glare on the dark ground.
  static const dark = Color(0xFFEDE6D6);

  static const ink = WarangColors.lightInk;
  static const inkSoft = WarangColors.lightSoft;
  static const line = Color(0xFFD9CFB8);

  static Color of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Pops [child] in the first time [id] is shown in a session.
class PopOnce extends StatefulWidget {
  const PopOnce({super.key, required this.id, required this.child});

  final String id;
  final Widget child;

  /// Ids shown this session.
  static final Set<String> _shown = {};

  @visibleForTesting
  static void resetSession() => _shown.clear();

  @override
  State<PopOnce> createState() => _PopOnceState();
}

class _PopOnceState extends State<PopOnce> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (PopOnce._shown.add(widget.id) && !WarangMotion.reduced(context)) {
      _pop.value = 0;
      _pop.animateWith(WarangMotion.pop.simulate(0, 1));
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _pop,
      builder: (context, child) =>
          Transform.scale(scale: _pop.value.clamp(0.0, 1.2), child: child),
      child: widget.child,
    ),
  );
}

/// A tilt in degrees from -[limit] to +[limit], fixed by [id] so it never
/// changes between visits.
double keepsakeTilt(String id, {int limit = 8}) {
  var hash = 0;
  for (final unit in id.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return (hash % (limit * 2 + 1)) - limit.toDouble();
}

// --------------------------------------------------------------- badges

/// An earned FEAT-004 badge: a die-cut sticker of a thing from a Philippine
/// trip. Each category has its own outline, and each tier adds to its scene.
///
/// The art comes from `assets/badges/<category>-<tier>.webp`. The title is
/// written by the caller, so a long one is never cut.
class WarangBadge extends StatelessWidget {
  const WarangBadge({
    super.key,
    required this.id,
    required this.categoryKey,
    required this.tier,
    this.size = 96,
  }) : assert(tier >= 1 && tier <= 4, 'A badge has tiers 1 to 4');

  final String id;
  final String categoryKey;
  final int tier;
  final double size;

  static String asset(String categoryKey, int tier) =>
      'assets/badges/$categoryKey-$tier.webp';

  @override
  Widget build(BuildContext context) => PopOnce(
    id: id,
    child: Image.asset(
      asset(categoryKey, tier),
      width: size,
      height: size,
      cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
      excludeFromSemantics: true,
    ),
  );
}

// ------------------------------------------------------------- counters

/// A plain counter: a large number over its word.
class WarangCount extends StatefulWidget {
  const WarangCount({
    super.key,
    required this.id,
    required this.number,
    required this.word,
    this.countUp = false,
  });

  final String id;
  final int number;

  /// The singular noun; more than one adds an "s".
  final String word;

  /// Counts up from zero (`count`) the first time it is shown in a session.
  final bool countUp;

  @override
  State<WarangCount> createState() => _WarangCountState();
}

class _WarangCountState extends State<WarangCount> {
  bool _counting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.countUp &&
        PopOnce._shown.add(widget.id) &&
        !WarangMotion.reduced(context)) {
      _counting = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    final word = widget.number == 1 ? widget.word : '${widget.word}s';
    return Semantics(
      container: true,
      label: '${widget.number} $word',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<int>(
            tween: IntTween(
              begin: _counting ? 0 : widget.number,
              end: widget.number,
            ),
            duration: WarangMotion.count,
            curve: WarangMotion.countCurve,
            builder: (context, value, _) => Text(
              '$value',
              style: WarangType.displayL.copyWith(color: neutrals.ink),
            ),
          ),
          Text(word, style: WarangType.meta.copyWith(color: neutrals.inkSoft)),
        ],
      ),
    );
  }
}

/// A row of counters that wraps at large text sizes.
class WarangCounts extends StatelessWidget {
  const WarangCounts({super.key, required this.children});

  final List<WarangCount> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 30, runSpacing: 12, children: children);
}

// ------------------------------------------------------------- postmark

/// An ink postmark: the town on a ring around the day, the time below it,
/// and four cancel waves. It has no fill, so it belongs on paper or on the
/// plain page, never on a photo.
class WarangPostmark extends StatelessWidget {
  const WarangPostmark({
    super.key,
    required this.id,
    required this.date,
    this.town,
    this.ink,
  });

  final String id;
  final DateTime date;

  /// Left out when it is not known; the ring then holds only the time.
  final String? town;

  /// Defaults to the sea colour that reads on [WarangPaper].
  final Color? ink;

  static const size = Size(116, 80);

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: [
      'Postmark',
      ?town,
      DateFormat('d MMM yyyy').format(date),
    ].join(', '),
    excludeSemantics: true,
    child: PopOnce(
      id: id,
      child: Transform.rotate(
        angle: keepsakeTilt(id, limit: 6) * math.pi / 180,
        child: CustomPaint(
          size: size,
          painter: _PostmarkPainter(
            ink: ink ?? WarangKeepsake.dagat.lightText,
            town: town,
            day: DateFormat('d MMM').format(date),
            year: '${date.year}',
            time: DateFormat('h:mm a').format(date).toLowerCase(),
          ),
        ),
      ),
    ),
  );
}

class _PostmarkPainter extends CustomPainter {
  const _PostmarkPainter({
    required this.ink,
    required this.day,
    required this.year,
    required this.time,
    this.town,
  });

  final Color ink;
  final String? town;
  final String day;
  final String year;
  final String time;

  static const _outer = 37.0;
  static const _inner = 23.5;

  /// The room for the day across the inner ring.
  static const _dayWidth = 37.0;

  /// The widest arc the town may take, so it never meets the time.
  static const _townSweep = 200 * math.pi / 180;

  static TextPainter _text(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: ui.TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(_outer + 2, size.height / 2);
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2;
    canvas.drawCircle(centre, _outer, stroke);
    canvas.drawCircle(centre, _inner, stroke..strokeWidth = 1.4);

    // The waves start clear of the ring and run off to the right.
    stroke.strokeWidth = 2;
    for (var line = 0; line < 4; line++) {
      final dy = (line - 1.5) * 12;
      final y = centre.dy + dy;
      var x = centre.dx + math.sqrt((_outer + 5) * (_outer + 5) - dy * dy);
      final path = Path()..moveTo(x, y);
      for (var up = true; x + 11 <= size.width; up = !up, x += 11) {
        path.relativeQuadraticBezierTo(5.5, up ? -6 : 6, 11, 0);
      }
      canvas.drawPath(path, stroke);
    }

    var dayStyle = WarangType.stampNumber.copyWith(fontSize: 14, color: ink);
    var dayText = _text(day, dayStyle);
    if (dayText.width > _dayWidth) {
      dayStyle = dayStyle.copyWith(fontSize: 14 * _dayWidth / dayText.width);
      dayText.dispose();
      dayText = _text(day, dayStyle);
    }
    dayText.paint(canvas, centre + Offset(-dayText.width / 2, -12));
    dayText.dispose();
    final small = WarangType.caption.copyWith(
      fontSize: 10,
      height: 1.1,
      letterSpacing: .2,
      color: ink,
    );
    final yearText = _text(year, small);
    yearText.paint(canvas, centre + Offset(-yearText.width / 2, 4));
    yearText.dispose();

    final name = town;
    if (name != null && name.isNotEmpty) {
      _onRing(canvas, centre, name, small, top: true);
    }
    _onRing(canvas, centre, time, small, top: false);
  }

  /// Writes [text] in the band between the two rings, centred at the top or
  /// at the bottom. A name too long for its arc is written smaller.
  void _onRing(
    Canvas canvas,
    Offset centre,
    String text,
    TextStyle style, {
    required bool top,
  }) {
    const radius = (_outer + _inner) / 2;
    var letters = [for (final c in text.characters) _text(c, style)];
    double sweepOf(List<TextPainter> all) =>
        all.fold(0.0, (sum, letter) => sum + letter.width) / radius;
    final wide = sweepOf(letters);
    if (wide > _townSweep) {
      for (final letter in letters) {
        letter.dispose();
      }
      final smaller = style.copyWith(
        fontSize: style.fontSize! * _townSweep / wide,
      );
      letters = [for (final c in text.characters) _text(c, smaller)];
    }
    var angle = (top ? -1 : 1) * sweepOf(letters) / 2;
    for (final letter in letters) {
      final half = letter.width / radius / 2;
      angle += top ? half : -half;
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      canvas.rotate(angle);
      letter.paint(
        canvas,
        Offset(-letter.width / 2, (top ? -radius : radius) - letter.height / 2),
      );
      canvas.restore();
      angle += top ? half : -half;
      letter.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _PostmarkPainter old) =>
      old.ink != ink ||
      old.town != town ||
      old.day != day ||
      old.year != year ||
      old.time != time;
}

// -------------------------------------------------------------- postage

/// A perforated postage stamp with a small scene, for the corner of a News
/// postcard. Only decoration, so it is hidden from screen readers.
class WarangPostage extends StatelessWidget {
  const WarangPostage({
    super.key,
    required this.id,
    required this.badgeKey,
    required this.label,
  });

  final String id;

  /// The badge category whose object is on the stamp.
  final String badgeKey;
  final String label;

  static const size = Size(68, 84);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: keepsakeTilt(id, limit: 4) * math.pi / 180,
      child: CustomPaint(
        size: size,
        painter: const _PostagePainter(),
        child: SizedBox.fromSize(
          size: size,
          child: MediaQuery.withNoTextScaling(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    top: 2,
                    left: 3,
                    child: Text(
                      label,
                      style: WarangType.stampNumber.copyWith(
                        fontSize: 11,
                        color: WarangPaper.ink,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 2,
                    child: Image.asset(
                      WarangBadge.asset(badgeKey, 1),
                      width: 50,
                      cacheWidth: (50 * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PostagePainter extends CustomPainter {
  const _PostagePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final holes = Path();
    void row(int count, Offset Function(double t) at) {
      for (var index = 0; index <= count; index++) {
        holes.addOval(Rect.fromCircle(center: at(index / count), radius: 2.6));
      }
    }

    row(8, (t) => Offset(size.width * t, 0));
    row(8, (t) => Offset(size.width * t, size.height));
    row(10, (t) => Offset(0, size.height * t));
    row(10, (t) => Offset(size.width, size.height * t));
    final paper = Path.combine(
      PathOperation.difference,
      Path()..addRect(rect),
      holes,
    );
    canvas.drawPath(
      paper.shift(const Offset(0, 1.5)),
      Paint()
        ..color = const Color(0x552B1D14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
    );
    canvas.drawPath(paper, Paint()..color = Colors.white);

    final scene = rect.deflate(7);
    canvas.save();
    canvas.clipRect(scene);
    canvas.drawRect(scene, Paint()..color = const Color(0xFF9CD6EE));
    canvas.drawCircle(
      scene.topRight + const Offset(-11, 13),
      6,
      Paint()..color = const Color(0xFFF2B84B),
    );
    canvas.drawPath(
      Path()
        ..moveTo(scene.left, scene.bottom - 24)
        ..quadraticBezierTo(
          scene.left + 16,
          scene.bottom - 36,
          scene.center.dx,
          scene.bottom - 27,
        )
        ..quadraticBezierTo(
          scene.right - 12,
          scene.bottom - 34,
          scene.right,
          scene.bottom - 26,
        )
        ..lineTo(scene.right, scene.bottom)
        ..lineTo(scene.left, scene.bottom)
        ..close(),
      Paint()..color = const Color(0xFF6F9F3F),
    );
    canvas.drawRect(
      Rect.fromLTRB(scene.left, scene.bottom - 13, scene.right, scene.bottom),
      Paint()..color = const Color(0xFF2FA7A0),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PostagePainter old) => false;
}

// --------------------------------------------------------------- ticket

/// A trip's ticket: a stripe in the trip colour, its dates, and a stub with
/// its number of days.
class WarangTicket extends StatelessWidget {
  const WarangTicket({
    super.key,
    required this.tone,
    required this.title,
    required this.detail,
    required this.days,
  });

  final KeepsakeTone tone;
  final String title;
  final String detail;
  final int days;

  static const _stub = 62.0;

  @override
  Widget build(BuildContext context) {
    final ink = WarangType.meta.copyWith(color: WarangPaper.inkSoft);
    final word = days == 1 ? 'day' : 'days';
    return Semantics(
      container: true,
      label: '$title, $detail, $days $word',
      excludeSemantics: true,
      child: CustomPaint(
        painter: WarangTicketPainter(
          paper: WarangPaper.of(context),
          stripe: tone.fill,
          stub: _stub,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 9, 8, 9),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: WarangType.body.copyWith(
                            color: WarangPaper.ink,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(detail, style: ink),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: _stub,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 6, 8, 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$days',
                            style: WarangType.displayM.copyWith(
                              color: WarangPaper.ink,
                              height: 1,
                            ),
                          ),
                          Text(word, style: ink.copyWith(height: 1.2)),
                        ],
                      ),
                    ),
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

/// The ticket's paper: a stripe on the left, a stub on the right, and a
/// notch and a dotted tear line between them.
class WarangTicketPainter extends CustomPainter {
  const WarangTicketPainter({
    required this.paper,
    required this.stripe,
    required this.stub,
    this.corner = 0,
    this.notch = 7,
    this.lifted = false,
  });

  final Color paper;
  final Color stripe;

  /// The stub's width; 0 draws a ticket without a stub.
  final double stub;

  /// The radius of the outer corners.
  final double corner;
  final double notch;

  /// Draws a shadow, for a ticket that lies over the map.
  final bool lifted;

  @override
  void paint(Canvas canvas, Size size) {
    final tear = size.width - stub;
    final bite = Radius.circular(notch);
    final round = Radius.circular(corner);
    final shape = Path()..moveTo(corner, 0);
    if (stub > 0) {
      shape
        ..lineTo(tear - notch, 0)
        ..arcToPoint(Offset(tear + notch, 0), radius: bite, clockwise: false);
    }
    shape
      ..lineTo(size.width - corner, 0)
      ..arcToPoint(Offset(size.width, corner), radius: round)
      ..lineTo(size.width, size.height - corner)
      ..arcToPoint(Offset(size.width - corner, size.height), radius: round);
    if (stub > 0) {
      shape
        ..lineTo(tear + notch, size.height)
        ..arcToPoint(
          Offset(tear - notch, size.height),
          radius: bite,
          clockwise: false,
        );
    }
    shape
      ..lineTo(corner, size.height)
      ..arcToPoint(Offset(0, size.height - corner), radius: round)
      ..lineTo(0, corner)
      ..arcToPoint(Offset(corner, 0), radius: round)
      ..close();
    if (lifted) {
      canvas.drawPath(
        shape.shift(const Offset(0, 5)),
        Paint()
          ..color = const Color(0x40000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
    canvas
      ..drawPath(shape, Paint()..color = paper)
      ..save()
      ..clipPath(shape)
      ..drawRect(Rect.fromLTWH(0, 0, 13, size.height), Paint()..color = stripe)
      ..restore();
    final line = Paint()
      ..color = WarangPaper.ink
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8;
    canvas.drawPath(shape, line);
    if (stub <= 0) return;
    for (var y = notch + 6; y < size.height - notch - 4; y += 6) {
      canvas.drawLine(Offset(tear, y), Offset(tear, y + .1), line);
    }
  }

  @override
  bool shouldRepaint(covariant WarangTicketPainter old) =>
      old.paper != paper ||
      old.stripe != stripe ||
      old.stub != stub ||
      old.corner != corner ||
      old.notch != notch ||
      old.lifted != lifted;
}

// ----------------------------------------------------------- flat cards

/// A card that only holds information or a list of rows: flat, with a
/// hairline. Raised clay is kept for things that a person can press.
class WarangFlatCard extends StatelessWidget {
  const WarangFlatCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    return ClaySurface(
      depth: ClayDepth.flat,
      color: neutrals.surfaceRaised,
      outline: BorderSide(color: neutrals.hairline),
      borderRadius: BorderRadius.circular(WarangRadius.card),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}
