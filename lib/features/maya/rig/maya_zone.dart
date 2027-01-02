import 'package:flutter/rendering.dart';

import 'maya_painter.dart';
import 'maya_paths.g.dart';

/// Interactive touch zones on Gala derived directly from the traced paths in
/// [mayaPartSpecs] (FEAT-006 REQ-004, REQ-005).
enum MayaZone {
  head,
  belly,
  leftWing,
  rightWing,
  camera;

  /// Minimum widget dimension at which per-zone hit testing is active.
  /// Below this size only the whole-body tap plays (REQ-005).
  static const double minZoneSize = 56.0;

  /// Resolves the interactive zone under [localPosition] in a box of [size],
  /// testing the existing traced paths transformed by [pose].
  ///
  /// Returns `null` when [size] is smaller than [minZoneSize] or when the tap
  /// misses every zone path.
  static MayaZone? hitTest({
    required Offset localPosition,
    required Size size,
    required Set<MayaPartId> parts,
    MayaRigPose pose = MayaRigPose.rest,
  }) {
    if (size.shortestSide < minZoneSize) return null;
    final artPoint = MayaPainter.localToArt(localPosition, size);
    if (artPoint == null) return null;

    // Front-most and specific parts first: camera (only when visible), then
    // head (painted over body/belly), wings, and belly (+ bellyW).
    if (parts.contains(MayaPartId.camera) &&
        MayaPainter.partContains(MayaPartId.camera, artPoint, pose: pose)) {
      return MayaZone.camera;
    }
    if (parts.contains(MayaPartId.head) &&
        MayaPainter.partContains(MayaPartId.head, artPoint, pose: pose)) {
      return MayaZone.head;
    }
    if (parts.contains(MayaPartId.rightWing) &&
        MayaPainter.partContains(MayaPartId.rightWing, artPoint, pose: pose)) {
      return MayaZone.rightWing;
    }
    // The left wing is drawn folded while it lifts the binoculars.
    for (final wing in const [MayaPartId.leftWing, MayaPartId.wingRaised]) {
      if (parts.contains(wing) &&
          MayaPainter.partContains(wing, artPoint, pose: pose)) {
        return MayaZone.leftWing;
      }
    }
    if ((parts.contains(MayaPartId.belly) &&
            MayaPainter.partContains(MayaPartId.belly, artPoint, pose: pose)) ||
        (parts.contains(MayaPartId.bellyW) &&
            MayaPainter.partContains(
              MayaPartId.bellyW,
              artPoint,
              pose: pose,
            ))) {
      return MayaZone.belly;
    }
    return null;
  }

  /// The representative [MayaPartId] for this zone.
  MayaPartId get partId => switch (this) {
    MayaZone.head => MayaPartId.head,
    MayaZone.belly => MayaPartId.belly,
    MayaZone.leftWing => MayaPartId.leftWing,
    MayaZone.rightWing => MayaPartId.rightWing,
    MayaZone.camera => MayaPartId.camera,
  };

  /// Maps this zone's rest-pose pivot/centre into widget-local coordinates for
  /// a box of [size], useful for tests and layout inspection.
  Offset localCenter(Size size, {MayaRigPose pose = MayaRigPose.rest}) {
    final fit = applyBoxFit(BoxFit.contain, MayaPainter.canvasRect.size, size);
    final target = Alignment.center.inscribe(
      fit.destination,
      Offset.zero & size,
    );
    final scale = target.width / MayaArtCanvas.width;
    final bounds = MayaPainter.boundsOf({partId});
    final artCenter = switch (this) {
      // Lower-centre of the belly clears the overlapping chin of the head.
      MayaZone.belly => Offset(
        bounds.center.dx,
        bounds.top + bounds.height * 0.72,
      ),
      // Upper-centre of the head clears the beak/neck boundary.
      MayaZone.head => Offset(
        bounds.center.dx,
        bounds.top + bounds.height * 0.45,
      ),
      _ => bounds.center,
    };
    final moved = MatrixUtils.transformPoint(
      MayaPainter.matrixOf(partId, pose),
      artCenter,
    );
    return Offset(
      target.left + moved.dx * scale,
      target.top + moved.dy * scale,
    );
  }
}
