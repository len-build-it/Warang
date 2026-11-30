// Renders the FEAT-006 Phase 1 traced Gala parts sheet for Len's Art stop.
//
// Run:
//   flutter test --no-pub tool/maya/render_parts_sheet_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/features/maya/rig/maya_paths.g.dart';

class _PartsPainter extends CustomPainter {
  const _PartsPainter(this.parts, {this.showPivot = false});

  final List<MayaPartId> parts;
  final bool showPivot;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.width / MayaArtCanvas.width).clamp(
      0.01,
      size.height / MayaArtCanvas.height,
    );
    final dx = (size.width - MayaArtCanvas.width * scale) / 2;
    final dy = (size.height - MayaArtCanvas.height * scale) / 2;
    canvas
      ..save()
      ..translate(dx, dy)
      ..scale(scale);

    for (final id in parts) {
      final spec = mayaPartSpecs[id]!;
      // Fill before stroke, shapes in list order.
      for (final shape in spec.shapes) {
        final path = buildMayaPath(shape.commands);
        if (shape.fillHex case final fill?) {
          canvas.drawPath(
            path,
            Paint()
              ..color = Color(fill)
              ..style = PaintingStyle.fill,
          );
        }
        if (shape.strokeHex case final stroke?) {
          canvas.drawPath(
            path,
            Paint()
              ..color = Color(stroke)
              ..style = PaintingStyle.stroke
              ..strokeWidth = shape.strokeWidth
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        }
      }
      if (showPivot) {
        final p = spec.pivot;
        final cross = Paint()
          ..color = const Color(0xFFD93838)
          ..strokeWidth = 3.0;
        canvas
          ..drawLine(Offset(p.dx - 10, p.dy), Offset(p.dx + 10, p.dy), cross)
          ..drawLine(Offset(p.dx, p.dy - 10), Offset(p.dx, p.dy + 10), cross);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PartsPainter oldDelegate) => false;
}

void main() {
  testWidgets('render FEAT-006 Phase 1 Gala parts sheet', (tester) async {
    final fontBytes = File(
      'assets/fonts/AtkinsonHyperlegibleNext-Regular.ttf',
    ).readAsBytesSync();
    final loader = FontLoader('Atkinson Hyperlegible Next')
      ..addFont(Future.value(ByteData.view(fontBytes.buffer)));
    await loader.load();

    tester.view.physicalSize = const Size(1200, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Rest pose, painted in MayaPartId order (the rig's paint order).
    const assembledOrder = [
      MayaPartId.tail,
      MayaPartId.camera,
      MayaPartId.leftWing,
      MayaPartId.body,
      MayaPartId.belly,
      MayaPartId.bellyW,
      MayaPartId.rightWing,
      MayaPartId.leftFoot,
      MayaPartId.rightFoot,
      MayaPartId.head,
      MayaPartId.cheeks,
      MayaPartId.eyesHappy,
      MayaPartId.beakOpen,
    ];

    final sourceBytes = File(
      'tool/maya/source/gala_source.png',
    ).readAsBytesSync();
    final sourceImage = MemoryImage(sourceBytes);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Atkinson Hyperlegible Next'),
        home: Scaffold(
          backgroundColor: const Color(0xFFF6F2EA),
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'FEAT-006 Phase 1 - Gala Traced Parts Sheet (Art Stop)',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F1A16),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _Tile(
                        label:
                            'Source: tool/maya/source/gala_source.png (1254x1254)',
                        height: 240,
                        child: Image(image: sourceImage, fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: _Tile(
                        label: 'Traced Vector Rest Pose (13 base parts)',
                        height: 240,
                        child: CustomPaint(
                          painter: _PartsPainter(assembledOrder),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: GridView.count(
                    crossAxisCount: 6,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.92,
                    children: [
                      for (final id in MayaPartId.values)
                        _Tile(
                          label: id.name,
                          background: id == MayaPartId.bellyW
                              ? const Color(0xFFEEDBBE)
                              : Colors.white,
                          child: CustomPaint(
                            painter: _PartsPainter([id], showPivot: true),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(sourceImage, tester.element(find.byType(Scaffold)));
    });
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        '../../docs/evidence/FEAT-006/phase-1/gala_parts_sheet.png',
      ),
    );
  });
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.child,
    this.height,
    this.background = Colors.white,
  });

  final String label;
  final Widget child;
  final double? height;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6CEC2)),
      ),
      child: Column(
        children: [
          Expanded(
            child: Center(child: SizedBox.expand(child: child)),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Color(0xFF3E352D)),
          ),
        ],
      ),
    );
  }
}
