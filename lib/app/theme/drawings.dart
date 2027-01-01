/// Small drawings in Gala's line style: ink outlines on flat colours.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'palette.dart';

/// Gala's silver camera, the picture on the capture button.
class GalaCamera extends StatelessWidget {
  const GalaCamera({super.key, this.size = 54});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _GalaCameraPainter());
}

/// Drawn on a 100 by 100 grid, leaning a little to the left as Gala holds it.
class _GalaCameraPainter extends CustomPainter {
  const _GalaCameraPainter();

  static const _ink = Color(0xFF14130F);
  static const _silver = Color(0xFFD3D1CB);
  static const _leather = Color(0xFF474541);
  static const _rim = Color(0xFF7D7A74);
  static const _glass = Color(0xFF2B2A27);
  static const _shine = Color(0xFFFBFAF5);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100, size.height / 100)
      ..translate(50, 50)
      ..rotate(-.12)
      ..translate(-50, -50);
    Paint fill(Color color) => Paint()..color = color;
    final line = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeJoin = StrokeJoin.round;
    void box(Rect rect, double radius, Color color) {
      final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
      canvas
        ..drawRRect(shape, fill(color))
        ..drawRRect(shape, line);
    }

    // The shutter dial and the viewfinder, behind the body.
    box(const Rect.fromLTWH(14, 17, 22, 14), 4, _leather);
    box(const Rect.fromLTWH(46, 13, 32, 18), 5, _silver);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(52, 18, 20, 7),
        const Radius.circular(2.5),
      ),
      fill(_shine),
    );

    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(5, 26, 90, 58),
      const Radius.circular(9),
    );
    canvas
      ..drawRRect(body, fill(_silver))
      ..drawRect(const Rect.fromLTWH(5, 42, 90, 32), fill(_leather))
      ..drawRRect(body, line);

    const light = Offset(21, 41);
    const lens = Offset(58, 56);
    canvas
      ..drawCircle(light, 6, fill(_ink))
      ..drawCircle(light, 3.4, fill(WarangKeepsake.amber.fill))
      ..drawCircle(lens, 27, fill(_ink))
      ..drawCircle(lens, 21, fill(_rim))
      ..drawCircle(lens, 16.5, fill(_ink))
      ..drawCircle(lens, 12, fill(_glass))
      ..drawCircle(lens + const Offset(5, -5.5), 4.6, fill(_shine))
      ..restore();
  }

  @override
  bool shouldRepaint(covariant _GalaCameraPainter oldDelegate) => false;
}

/// An empty place in a photo album: photo corners in the trip's colour and
/// a pencil sketch of an island, shown where there is no photo.
class AlbumSpot extends StatelessWidget {
  const AlbumSpot({super.key, this.tone, this.corners = true});

  /// The trip's colour; amber when the photo belongs to no trip.
  final KeepsakeTone? tone;

  /// Off inside a round pin, which would cut the corners away.
  final bool corners;

  /// The page itself, also shown while a photo loads.
  static const page = Color(0xFFF1EBDC);

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _AlbumSpotPainter(
      corner: corners ? (tone ?? WarangKeepsake.amber).fill : null,
    ),
  );
}

class _AlbumSpotPainter extends CustomPainter {
  const _AlbumSpotPainter({required this.corner});

  final Color? corner;

  static const _pencil = Color(0xFF8C8570);

  /// Below this the sketch is too small to read, so only the corners stay.
  static const _sketchFrom = 56.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AlbumSpot.page);
    final unit = size.shortestSide / 100;
    if (unit <= 0) return;
    final corner = this.corner;
    if (corner == null || size.shortestSide >= _sketchFrom) {
      _sketch(canvas, size, unit);
    }
    if (corner != null) _corners(canvas, size, unit, Paint()..color = corner);
  }

  void _sketch(Canvas canvas, Size size, double unit) {
    final pencil = Paint()
      ..color = _pencil
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, 2 * unit) / unit
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const sun = Offset(66, 35);
    canvas
      ..save()
      ..translate(size.width / 2 - 50 * unit, size.height / 2 - 50 * unit)
      ..scale(unit)
      ..drawCircle(
        sun,
        9,
        Paint()..color = WarangKeepsake.amber.fill.withValues(alpha: .55),
      )
      ..drawCircle(sun, 9, pencil)
      ..drawPath(
        Path()
          ..moveTo(18, 62)
          ..quadraticBezierTo(30, 40, 41, 47)
          ..quadraticBezierTo(50, 52, 57, 62),
        pencil,
      )
      ..drawLine(const Offset(14, 62), const Offset(86, 62), pencil);
    for (final wave in const [Offset(26, 71), Offset(50, 76), Offset(62, 70)]) {
      canvas.drawPath(
        Path()
          ..moveTo(wave.dx, wave.dy)
          ..relativeQuadraticBezierTo(4, -4, 8, 0)
          ..relativeQuadraticBezierTo(4, 4, 8, 0),
        pencil,
      );
    }
    canvas.restore();
  }

  void _corners(Canvas canvas, Size size, double unit, Paint paint) {
    // Real photo corners do not grow with the print.
    final side = math.min(19 * unit, 36.0);
    final inset = math.min(5 * unit, 10.0);
    void corner(double x, double y, double dx, double dy) => canvas.drawPath(
      Path()
        ..moveTo(x, y)
        ..lineTo(x + dx * side, y)
        ..lineTo(x, y + dy * side)
        ..close(),
      paint,
    );
    corner(inset, inset, 1, 1);
    corner(size.width - inset, inset, -1, 1);
    corner(inset, size.height - inset, 1, -1);
    corner(size.width - inset, size.height - inset, -1, -1);
  }

  @override
  bool shouldRepaint(covariant _AlbumSpotPainter oldDelegate) =>
      oldDelegate.corner != corner;
}
