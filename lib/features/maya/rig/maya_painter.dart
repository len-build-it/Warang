import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'maya_paths.g.dart';

/// How one part moves away from its rest position (FEAT-006 REQ-001).
///
/// [angle] turns the part around its pivot, [scale] grows it from its
/// pivot, and [offset] moves it, all in [MayaArtCanvas] units. A part's
/// children (see [mayaPartParent]) move with it.
@immutable
class MayaPartTransform {
  const MayaPartTransform({
    this.angle = 0,
    this.offset = Offset.zero,
    this.scale = 1,
    this.scaleX,
    this.scaleY,
    this.opacity = 1,
  });

  static const rest = MayaPartTransform();

  final double angle;
  final Offset offset;
  final double scale;
  final double? scaleX;
  final double? scaleY;
  final double opacity;

  double get effectiveScaleX => scaleX ?? scale;
  double get effectiveScaleY => scaleY ?? scale;

  @override
  bool operator ==(Object other) =>
      other is MayaPartTransform &&
      other.angle == angle &&
      other.offset == offset &&
      other.scale == scale &&
      other.scaleX == scaleX &&
      other.scaleY == scaleY &&
      other.opacity == opacity;

  @override
  int get hashCode =>
      Object.hash(angle, offset, scale, scaleX, scaleY, opacity);
}

/// The transform of every part that is not at rest.
@immutable
class MayaRigPose {
  const MayaRigPose([this.parts = const {}]);

  static const rest = MayaRigPose();

  final Map<MayaPartId, MayaPartTransform> parts;

  MayaPartTransform operator [](MayaPartId id) =>
      parts[id] ?? MayaPartTransform.rest;

  @override
  bool operator ==(Object other) =>
      other is MayaRigPose && mapEquals(other.parts, parts);

  @override
  int get hashCode => Object.hashAllUnordered(
    parts.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );
}

/// The part each part hangs from: everything hangs from the body; the face
/// and the hats from the head; what Gala holds from the raised left wing.
MayaPartId? mayaPartParent(MayaPartId id) => switch (id) {
  MayaPartId.body => null,
  MayaPartId.cheeks ||
  MayaPartId.eyesHappy ||
  MayaPartId.eyesOpen ||
  MayaPartId.eyesClosed ||
  MayaPartId.eyesSwirl ||
  MayaPartId.beakOpen ||
  MayaPartId.beakClosed ||
  MayaPartId.propBinoculars ||
  MayaPartId.propNightcap ||
  MayaPartId.propPartyHat => MayaPartId.head,
  MayaPartId.camera ||
  MayaPartId.propBag ||
  MayaPartId.propPostcard ||
  MayaPartId.propBinocularsHeld => MayaPartId.leftWing,
  _ => MayaPartId.body,
};

/// Paints Gala from the traced parts in [MayaPartId] order, scaled into its
/// box like `BoxFit.contain`, each visible part moved by [pose].
///
/// With [crop], only that rectangle of [MayaArtCanvas] is fitted into the
/// box and clipped to it (the head-only avatar). Without it nothing is
/// clipped: wing tips and hats reach slightly past [MayaArtCanvas].
class MayaPainter extends CustomPainter {
  const MayaPainter({
    required this.parts,
    this.pose = MayaRigPose.rest,
    this.crop,
    this.flash = 0,
  });

  /// The parts to draw; any order, they are painted in [MayaPartId] order.
  final Set<MayaPartId> parts;
  final MayaRigPose pose;
  final Rect? crop;

  /// Strength (`0` to `1`) of the camera's flash burst, drawn at the
  /// camera's flash bulb and moving with the camera. `0` draws nothing.
  final double flash;

  /// The camera's flash bulb in [MayaArtCanvas] units, at rest.
  static const flashBulb = Offset(31.6, 33.1);

  static const canvasRect = Rect.fromLTWH(
    0,
    0,
    MayaArtCanvas.width,
    MayaArtCanvas.height,
  );

  static final Map<MayaPartId, List<_Shape>> _shapes = {};

  static List<_Shape> _shapesOf(MayaPartId id) => _shapes[id] ??= [
    for (final spec in mayaPartSpecs[id]!.shapes) _Shape.from(spec),
  ];

  /// The rest-pose bounds of [ids] in [MayaArtCanvas] units, outline
  /// included.
  static Rect boundsOf(Iterable<MayaPartId> ids) {
    Rect? bounds;
    for (final id in ids) {
      for (final shape in _shapesOf(id)) {
        final rect = shape.bounds;
        bounds = bounds == null ? rect : bounds.expandToInclude(rect);
      }
    }
    return bounds ?? Rect.zero;
  }

  /// The canvas matrix for [id] in [pose]: its own move about its pivot,
  /// after its parent's.
  static Matrix4 matrixOf(MayaPartId id, MayaRigPose pose) {
    final parent = mayaPartParent(id);
    final matrix = parent == null ? Matrix4.identity() : matrixOf(parent, pose);
    final move = pose[id];
    if (move == MayaPartTransform.rest) return matrix;
    final pivot = mayaPartSpecs[id]!.pivot;
    return matrix
      ..translateByDouble(
        pivot.dx + move.offset.dx,
        pivot.dy + move.offset.dy,
        0,
        1,
      )
      ..rotateZ(move.angle)
      ..scaleByDouble(move.effectiveScaleX, move.effectiveScaleY, 1, 1)
      ..translateByDouble(-pivot.dx, -pivot.dy, 0, 1);
  }

  /// Maps [local] inside a box of [size] into [MayaArtCanvas] coordinates
  /// using the same `BoxFit.contain` layout as [paint].
  static Offset? localToArt(Offset local, Size size, {Rect? crop}) {
    final source = crop ?? canvasRect;
    if (source.isEmpty || size.isEmpty) return null;
    final fit = applyBoxFit(BoxFit.contain, source.size, size);
    final target = Alignment.center.inscribe(
      fit.destination,
      Offset.zero & size,
    );
    final scale = target.width / source.width;
    if (scale <= 0) return null;
    return Offset(
      (local.dx - target.left) / scale + source.left,
      (local.dy - target.top) / scale + source.top,
    );
  }

  /// True when [artPoint] falls inside any cached shape path of [id] after
  /// transforming by [pose].
  static bool partContains(
    MayaPartId id,
    Offset artPoint, {
    MayaRigPose pose = MayaRigPose.rest,
  }) {
    final inverse = Matrix4.tryInvert(matrixOf(id, pose));
    if (inverse == null) return false;
    final local = MatrixUtils.transformPoint(inverse, artPoint);
    for (final shape in _shapesOf(id)) {
      if (shape.path.contains(local)) return true;
    }
    return false;
  }

  Matrix4 _matrixOf(MayaPartId id) => matrixOf(id, pose);

  double _opacityOf(MayaPartId id) {
    final parent = mayaPartParent(id);
    return pose[id].opacity * (parent == null ? 1 : _opacityOf(parent));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final source = crop ?? canvasRect;
    if (source.isEmpty || size.isEmpty) return;
    final fit = applyBoxFit(BoxFit.contain, source.size, size);
    final target = Alignment.center.inscribe(
      fit.destination,
      Offset.zero & size,
    );
    final scale = target.width / source.width;
    canvas.save();
    // The full figure may reach a little past its box (wing tips, hats) and
    // is never clipped; a crop is.
    if (crop != null) canvas.clipRect(Offset.zero & size);
    canvas
      ..translate(target.left, target.top)
      ..scale(scale)
      ..translate(-source.left, -source.top);
    for (final id in MayaPartId.values) {
      if (!parts.contains(id)) continue;
      final opacity = _opacityOf(id);
      if (opacity <= 0) continue;
      canvas
        ..save()
        ..transform(_matrixOf(id).storage);
      if (opacity < 1) {
        canvas.saveLayer(
          null,
          Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
        );
      }
      for (final shape in _shapesOf(id)) {
        shape.paint(canvas);
      }
      if (opacity < 1) canvas.restore();
      canvas.restore();
    }
    if (flash > 0 && parts.contains(MayaPartId.camera)) {
      canvas
        ..save()
        ..transform(_matrixOf(MayaPartId.camera).storage);
      _paintFlash(canvas, flash.clamp(0.0, 1.0));
      canvas.restore();
    }
    canvas.restore();
  }

  /// A camera flash: a soft glow, an eight-point starburst, and a hot core
  /// at the bulb, all growing with [strength].
  static void _paintFlash(Canvas canvas, double strength) {
    const centre = flashBulb;
    final glowRadius = 30 + 60 * strength;
    canvas.drawCircle(
      centre,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.fromRGBO(255, 255, 255, 0.95 * strength),
            Color.fromRGBO(255, 236, 170, 0.55 * strength),
            const Color.fromRGBO(255, 236, 170, 0),
          ],
          stops: const [0, 0.35, 1],
        ).createShader(Rect.fromCircle(center: centre, radius: glowRadius)),
    );
    final rays = Path();
    for (var i = 0; i < 8; i++) {
      final long = i.isEven;
      final length = (long ? 58.0 : 34.0) * (0.4 + 0.6 * strength);
      final half = long ? 5.0 : 3.4;
      final angle = i * math.pi / 4 - math.pi / 2;
      final dir = Offset(math.cos(angle), math.sin(angle));
      final side = Offset(-dir.dy, dir.dx) * half;
      rays
        ..moveTo(centre.dx + side.dx, centre.dy + side.dy)
        ..lineTo(centre.dx + dir.dx * length, centre.dy + dir.dy * length)
        ..lineTo(centre.dx - side.dx, centre.dy - side.dy)
        ..close();
    }
    canvas
      ..drawPath(rays, Paint()..color = Color.fromRGBO(255, 255, 255, strength))
      ..drawCircle(
        centre,
        7 + 6 * strength,
        Paint()..color = Color.fromRGBO(255, 255, 255, strength),
      );
  }

  @override
  bool shouldRepaint(MayaPainter oldDelegate) =>
      !setEquals(oldDelegate.parts, parts) ||
      oldDelegate.pose != pose ||
      oldDelegate.crop != crop ||
      oldDelegate.flash != flash;
}

/// One built shape: its path and its fill and stroke paints.
class _Shape {
  _Shape(this.path, this.fill, this.stroke);

  factory _Shape.from(MayaShapeSpec spec) => _Shape(
    buildMayaPath(spec.commands),
    switch (spec.fillHex) {
      final hex? => Paint()..color = Color(hex),
      null => null,
    },
    switch (spec.strokeHex) {
      final hex? =>
        Paint()
          ..color = Color(hex)
          ..style = PaintingStyle.stroke
          ..strokeWidth = spec.strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      null => null,
    },
  );

  final Path path;
  final Paint? fill;
  final Paint? stroke;

  Rect get bounds {
    final rect = path.getBounds();
    final stroke = this.stroke;
    return stroke == null ? rect : rect.inflate(stroke.strokeWidth / 2);
  }

  void paint(Canvas canvas) {
    if (fill case final fill?) canvas.drawPath(path, fill);
    if (stroke case final stroke?) canvas.drawPath(path, stroke);
  }
}
