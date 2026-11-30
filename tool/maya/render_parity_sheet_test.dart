// Renders the FEAT-006 Phase 2 parity sheet for Len's Parity stop: today's
// assets/maya/body.png Gala next to the traced rig, at the app's sizes, in
// light and dark, plus the avatar and the prop poses.
//
// Run:
//   flutter test --no-pub tool/maya/render_parity_sheet_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/app/theme/palette.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/features/maya/maya_companion.dart';

const _sizes = [40.0, 56.0, 120.0, 160.0];

/// Today's figure before FEAT-006: the whole bird as one image.
Widget _oldFigure(double size) => SizedBox.square(
  dimension: size,
  child: Image.asset('assets/maya/body.png', fit: BoxFit.contain),
);

/// Today's avatar before FEAT-006: a circle cropped from the 1254 artwork.
Widget _oldAvatar(double size) {
  const side = 1254.0;
  const face = Offset(650, 403);
  const radius = 214.0;
  final scale = size / (2 * radius);
  return SizedBox.square(
    dimension: size,
    child: ClipOval(
      child: ColoredBox(
        color: WarangKeepsake.amber.fill,
        child: Stack(
          children: [
            Positioned(
              left: size / 2 - face.dx * scale,
              top: size / 2 - face.dy * scale,
              width: side * scale,
              height: side * scale,
              child: Image.asset('design/warang-maya.png', fit: BoxFit.cover),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _newAvatar(double size) => ClipOval(
  child: ColoredBox(
    color: WarangKeepsake.amber.fill,
    child: MayaHead(size: size),
  ),
);

class _Panel extends StatelessWidget {
  const _Panel({required this.brightness});

  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final light = brightness == Brightness.light;
    final ink = light ? WarangColors.lightInk : WarangColors.darkInk;
    final label = TextStyle(fontSize: 13, color: ink);
    Widget pair(String name, Widget old, Widget rig) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 72, child: Text(name, style: label)),
          SizedBox(width: 176, child: Center(child: old)),
          const SizedBox(width: 12),
          SizedBox(width: 176, child: Center(child: rig)),
        ],
      ),
    );
    return Container(
      color: light ? WarangColors.lightSurface : WarangColors.darkSurface,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${brightness.name}: body.png (left) vs rig (right)',
            style: label.copyWith(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 8),
          for (final size in _sizes)
            pair(
              '${size.toInt()}',
              _oldFigure(size),
              MayaFigure(pose: MayaPose.idle, size: size),
            ),
          for (final size in const [42.0, 72.0])
            pair('avatar ${size.toInt()}', _oldAvatar(size), _newAvatar(size)),
        ],
      ),
    );
  }
}

class _Poses extends StatelessWidget {
  const _Poses();

  static const _poses = [
    MayaPose.packedBag,
    MayaPose.postcard,
    MayaPose.binoculars,
    MayaPose.sleepy,
    MayaPose.cheer,
    MayaPose.dizzy,
    MayaPose.sitting,
  ];

  @override
  Widget build(BuildContext context) => Container(
    color: WarangColors.lightSurface,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Poses with props (rig, 120; props were clay badges before)',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: WarangColors.lightInk,
          ),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final pose in _poses)
              Column(
                children: [
                  MayaFigure(pose: pose, size: 120),
                  const SizedBox(height: 6),
                  Text(
                    pose.name,
                    style: const TextStyle(
                      fontSize: 13,
                      color: WarangColors.lightInk,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    ),
  );
}

void main() {
  testWidgets('render FEAT-006 Phase 2 parity sheet', (tester) async {
    final fontBytes = File(
      'assets/fonts/AtkinsonHyperlegibleNext-Regular.ttf',
    ).readAsBytesSync();
    final loader = FontLoader('Atkinson Hyperlegible Next')
      ..addFont(Future.value(ByteData.view(fontBytes.buffer)));
    await loader.load();

    tester.view.physicalSize = const Size(1200, 860) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Atkinson Hyperlegible Next'),
        home: const DefaultTextStyle(
          style: TextStyle(fontFamily: 'Atkinson Hyperlegible Next'),
          child: ColoredBox(
            color: Color(0xFF8A8F83),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Panel(brightness: Brightness.light),
                    SizedBox(width: 2),
                    _Panel(brightness: Brightness.dark),
                  ],
                ),
                SizedBox(height: 2),
                SizedBox(width: 1200, child: _Poses()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final context = tester.element(find.byType(Column).first);
      await precacheImage(const AssetImage('assets/maya/body.png'), context);
      await precacheImage(const AssetImage('design/warang-maya.png'), context);
    });
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        '../../docs/evidence/FEAT-006/phase-2/parity_sheet.png',
      ),
    );
  });
}
