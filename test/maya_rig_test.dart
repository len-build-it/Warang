import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/app/theme/palette.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/features/maya/maya_companion.dart';
import 'package:warang/features/maya/rig/maya_painter.dart';
import 'package:warang/features/maya/rig/maya_paths.g.dart';

/// Draws [painter] into an image [size] square and returns its RGBA bytes.
Future<List<int>> _pixels(
  WidgetTester tester,
  CustomPainter painter,
  double size,
) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Center(
      child: RepaintBoundary(
        key: key,
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(painter: painter),
        ),
      ),
    ),
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List().toList();
  }))!;
}

/// The pixels where [a] and [b] differ, as (x, y) in an image [width] wide.
Set<(int, int)> _changed(List<int> a, List<int> b, int width) => {
  for (var i = 0; i < a.length; i += 4)
    if (a[i] != b[i] ||
        a[i + 1] != b[i + 1] ||
        a[i + 2] != b[i + 2] ||
        a[i + 3] != b[i + 3])
      ((i ~/ 4) % width, (i ~/ 4) ~/ width),
};

void main() {
  group('rest pose (REQ-001)', () {
    for (final brightness in Brightness.values) {
      for (final size in const [40.0, 56.0, 120.0, 160.0]) {
        final theme = brightness.name;
        testWidgets('at $size in $theme', (tester) async {
          // Captured at a phone's 3x, so the PNG shows real pixel quality.
          tester.view.devicePixelRatio = 3;
          tester.view.physicalSize = Size(size * 2 + 24, size + 16) * 3;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildWarangTheme(brightness),
              home: ColoredBox(
                color: brightness == Brightness.light
                    ? WarangColors.lightSurface
                    : WarangColors.darkSurface,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MayaFigure(pose: MayaPose.idle, size: size),
                      const SizedBox(width: 8),
                      // As the avatar shows it (C3).
                      ClipOval(
                        child: ColoredBox(
                          color: WarangKeepsake.amber.fill,
                          child: MayaHead(size: size),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
              'goldens/maya_rig/rest_${size.toInt()}_$theme.png',
            ),
          );
        });
      }
    }
  });

  testWidgets('a wing turns without moving the body (REQ-001)', (tester) async {
    final parts = MayaFigure.partsFor(MayaPose.idle);
    const size = 160.0;
    final rest = await _pixels(tester, MayaPainter(parts: parts), size);
    final waved = await _pixels(
      tester,
      MayaPainter(
        parts: parts,
        pose: const MayaRigPose({
          MayaPartId.rightWing: MayaPartTransform(angle: -.6),
        }),
      ),
      size,
    );
    final changed = _changed(rest, waved, size.toInt());
    expect(changed, isNotEmpty);

    // Every changed pixel lies within the wing's reach around its pivot:
    // the body, head, and feet do not move.
    const scale = size / MayaArtCanvas.width;
    const top = (size - MayaArtCanvas.height * scale) / 2;
    final wing = MayaPainter.boundsOf({MayaPartId.rightWing});
    final pivot = mayaPartSpecs[MayaPartId.rightWing]!.pivot;
    final reach = [
      wing.topLeft,
      wing.topRight,
      wing.bottomLeft,
      wing.bottomRight,
    ].map((corner) => (corner - pivot).distance).reduce(math.max);
    for (final (x, y) in changed) {
      final art = Offset((x + .5) / scale, (y + .5 - top) / scale);
      expect(
        (art - pivot).distance,
        lessThanOrEqualTo(reach + 2 / scale),
        reason: 'pixel ($x, $y) changed outside the wing',
      );
    }

    // The body's centre pixel is unchanged.
    final body = MayaPainter.boundsOf({MayaPartId.body}).center;
    final bx = (body.dx * scale).floor();
    final by = (body.dy * scale + top).floor();
    expect(changed.contains((bx, by)), isFalse);
  });

  testWidgets('the face moves with the head', (tester) async {
    final parts = MayaFigure.partsFor(MayaPose.idle);
    final rest = await _pixels(tester, MayaPainter(parts: parts), 160);
    final moved = await _pixels(
      tester,
      MayaPainter(
        parts: parts,
        pose: const MayaRigPose({
          MayaPartId.head: MayaPartTransform(offset: Offset(0, -20)),
        }),
      ),
      160,
    );
    final eyes = MayaPainter.boundsOf({MayaPartId.eyesHappy});
    const scale = 160 / MayaArtCanvas.width;
    const top = (160 - MayaArtCanvas.height * scale) / 2;
    // The pixel under the left eye at rest now shows the eye 20 higher.
    final x = (eyes.left * scale).round() + 1;
    final restRow = ((eyes.top + 2) * scale + top).round();
    final movedRow = ((eyes.top + 2 - 20) * scale + top).round();
    int at(List<int> image, int px, int py) => image[(py * 160 + px) * 4];
    expect(at(moved, x, movedRow), at(rest, x, restRow));
  });

  test('props replace the camera or sit on the head', () {
    expect(
      MayaFigure.partsFor(MayaPose.packedBag),
      allOf(contains(MayaPartId.propBag), isNot(contains(MayaPartId.camera))),
    );
    expect(
      MayaFigure.partsFor(MayaPose.postcard),
      allOf(
        contains(MayaPartId.propPostcard),
        isNot(contains(MayaPartId.camera)),
      ),
    );
    expect(
      MayaFigure.partsFor(MayaPose.sleepy),
      containsAll([
        MayaPartId.propNightcap,
        MayaPartId.eyesClosed,
        MayaPartId.beakClosed,
      ]),
    );
    expect(MayaFigure.partsFor(MayaPose.dizzy), contains(MayaPartId.eyesSwirl));
    expect(
      MayaFigure.partsFor(MayaPose.binoculars),
      allOf(
        contains(MayaPartId.propBinoculars),
        contains(MayaPartId.wingRaised),
        isNot(contains(MayaPartId.leftWing)),
        isNot(contains(MayaPartId.camera)),
        isNot(contains(MayaPartId.eyesHappy)),
      ),
    );
    expect(
      MayaFigure.partsFor(MayaPose.cheer),
      contains(MayaPartId.propPartyHat),
    );
    for (final pose in MayaPose.values) {
      final eyes = MayaFigure.partsFor(
        pose,
      ).where((id) => id.name.startsWith('eyes'));
      expect(eyes.length, lessThanOrEqualTo(1), reason: pose.name);
    }
  });
}
