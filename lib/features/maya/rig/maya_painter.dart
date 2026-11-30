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
    this.opacity = 1,
  });

  static const rest = MayaPartTransform();

  final double angle;
  final Offset offset;
  final double scale;
  final double opacity;

  @override
  bool operator ==(Object other) =>
      other is MayaPartTransform &&
      other.angle == angle &&
      other.offset == offset &&
      other.scale == scale &&
      other.opacity == opacity;

  @override
  int get hashCode => Object.hash(angle, offset, scale, opacity);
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
  MayaPartId.propPostcard => MayaPartId.leftWing,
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
  });

  /// The parts to draw; any order, they are painted in [MayaPartId] order.
  final Set<MayaPartId> parts;
  final MayaRigPose pose;
  final Rect? crop;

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

  /// The canvas matrix for [id]: its own move about its pivot, after its
  /// parent's.
  Matrix4 _matrixOf(MayaPartId id) {
    final parent = mayaPartParent(id);
    final matrix = parent == null ? Matrix4.identity() : _matrixOf(parent);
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
      ..scaleByDouble(move.scale, move.scale, 1, 1)
      ..translateByDouble(-pivot.dx, -pivot.dy, 0, 1);
  }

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
    canvas.restore();
  }

  @override
  bool shouldRepaint(MayaPainter oldDelegate) =>
      !setEquals(oldDelegate.parts, parts) ||
      oldDelegate.pose != pose ||
      oldDelegate.crop != crop;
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
