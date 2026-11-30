import 'package:flutter/widgets.dart';

import 'maya_painter.dart';
import 'maya_paths.g.dart';

/// Paints Gala from its traced parts in [pose] (FEAT-006 REQ-001).
class MayaRig extends StatelessWidget {
  const MayaRig({
    super.key,
    required this.parts,
    this.pose = MayaRigPose.rest,
    this.crop,
  });

  final Set<MayaPartId> parts;
  final MayaRigPose pose;
  final Rect? crop;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: MayaPainter(parts: parts, pose: pose, crop: crop),
  );
}
