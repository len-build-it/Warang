// FEAT-006 Phase 4: gaze tracking, gazeTarget, and MayaPlace.tour (REQ-003).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/features/maya/maya_companion.dart';
import 'package:warang/features/maya/rig/maya_gaze.dart';
import 'package:warang/features/maya/rig/maya_painter.dart';
import 'package:warang/features/maya/rig/maya_paths.g.dart';

Future<void> _pumpFrames(
  WidgetTester tester, [
  int count = 20,
  Duration step = const Duration(milliseconds: 30),
]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(step);
  }
}

void main() {
  setUp(() {
    MayaLines.reset();
    rootBundle.evict('assets/data/maya_lines.json');
    MayaCompanionState.clock = () => DateTime(2026, 6, 15, 12, 0);
    MayaCompanionState.resetMorningStretch();
    MayaCompanionState.randomFactory = () => math.Random(42);
  });

  tearDown(() {
    MayaCompanionState.clock = DateTime.now;
    MayaCompanionState.resetMorningStretch();
    MayaCompanionState.randomFactory = null;
  });

  test('MayaGaze.normalize clamps extreme targets inside unit circle', () {
    final farRight = MayaGaze.normalize(
      eyeOrigin: const Offset(200, 200),
      target: const Offset(5000, 200),
    );
    expect(farRight.dx, closeTo(1.0, 1e-6));
    expect(farRight.dy, closeTo(0.0, 1e-6));

    final farDiagonal = MayaGaze.normalize(
      eyeOrigin: const Offset(200, 200),
      target: const Offset(5000, 5000),
    );
    expect(farDiagonal.distance, closeTo(1.0, 1e-6));
    expect(farDiagonal.dx, greaterThan(0));
    expect(farDiagonal.dy, greaterThan(0));
  });

  testWidgets('eyes follow a finger dragged left and right, then ease back', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: const Scaffold(
          body: Center(child: MayaCompanion(size: 120, place: MayaPlace.about)),
        ),
      ),
    );
    await tester.pump();

    final state = tester.state<MayaCompanionState>(find.byType(MayaCompanion));
    final center = tester.getCenter(find.byType(MayaCompanion));

    // Finger down to the left of Gala.
    final gesture = await tester.startGesture(center + const Offset(-160, 40));
    await _pumpFrames(tester, 20);
    expect(state.gaze.dx, lessThan(-0.5));
    expect(
      state.stateMachine.rigPose[MayaPartId.eyesOpen].offset.dx,
      lessThan(-2.0),
    );
    expect(state.stateMachine.rigPose[MayaPartId.head].angle, lessThan(-0.02));

    // Eyes stay strictly inside the head bounds at extreme deflection.
    final headBounds = MayaPainter.boundsOf(const {MayaPartId.head});
    final eyeBounds = MayaPainter.boundsOf(const {MayaPartId.eyesOpen});
    final shiftedEyes = eyeBounds.shift(
      state.stateMachine.rigPose[MayaPartId.eyesOpen].offset,
    );
    expect(shiftedEyes.left, greaterThan(headBounds.left));
    expect(shiftedEyes.right, lessThan(headBounds.right));
    expect(shiftedEyes.top, greaterThan(headBounds.top));
    expect(shiftedEyes.bottom, lessThan(headBounds.bottom));

    // Drag to the right of Gala.
    await gesture.moveTo(center + const Offset(160, -40));
    await _pumpFrames(tester, 25);
    expect(state.gaze.dx, greaterThan(0.5));
    expect(
      state.stateMachine.rigPose[MayaPartId.eyesOpen].offset.dx,
      greaterThan(2.0),
    );
    expect(
      state.stateMachine.rigPose[MayaPartId.head].angle,
      greaterThan(0.02),
    );

    // Lift finger: eyes ease back toward centre.
    await gesture.up();
    await _pumpFrames(tester, 30);
    expect(state.gaze.distance, lessThan(0.08));
  });

  testWidgets(
    'gazeTarget moves eyes as target shifts, such as a typing caret',
    (tester) async {
      final target = ValueNotifier<Offset?>(null);
      addTearDown(target.dispose);
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildWarangTheme(Brightness.light),
          home: Scaffold(
            body: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                MayaCompanion(
                  size: 120,
                  place: MayaPlace.firstRun,
                  gazeTarget: target,
                ),
                const SizedBox(height: 32),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: TextField(
                    controller: controller,
                    onChanged: (value) {
                      // Simulate caret moving left-to-right across the 800-wide
                      // test canvas as characters arrive.
                      target.value = Offset(280 + value.length * 24.0, 520);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );

      await tester.enterText(find.byType(TextField), 'L');
      await _pumpFrames(tester, 20);
      final lookLeft = state.gaze.dx;
      expect(lookLeft, lessThan(0));

      await tester.enterText(find.byType(TextField), 'Lenard Angelo');
      await _pumpFrames(tester, 25);
      final lookRight = state.gaze.dx;
      expect(lookRight, greaterThan(lookLeft));
      expect(lookRight, greaterThan(0));

      // Clearing target returns gaze to centre.
      target.value = null;
      await _pumpFrames(tester, 30);
      expect(state.gaze.distance, lessThan(0.08));
    },
  );

  testWidgets('route gaze listener never absorbs taps on other controls', (
    tester,
  ) async {
    var buttonTaps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: Scaffold(
          body: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const MayaCompanion(size: 120, place: MayaPlace.about),
              const SizedBox(height: 48),
              ElevatedButton(
                onPressed: () => buttonTaps++,
                child: const Text('Tap me'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Tap me'));
    await tester.pump();
    expect(buttonTaps, 1);
  });

  testWidgets('reduced motion keeps gaze off for pointers and gazeTarget', (
    tester,
  ) async {
    final target = ValueNotifier<Offset?>(const Offset(400, 400));
    addTearDown(target.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            disableAnimations: true,
          ),
          child: Scaffold(
            body: Center(
              child: MayaCompanion(
                size: 120,
                place: MayaPlace.tour,
                gazeTarget: target,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final state = tester.state<MayaCompanionState>(find.byType(MayaCompanion));
    final gesture = await tester.startGesture(const Offset(350, 500));
    await tester.pump();
    expect(state.gaze, Offset.zero);
    expect(state.stateMachine.rigPose, MayaRigPose.rest);
    await gesture.up();
    await tester.pump();
  });

  testWidgets('MayaPlace.tour loads tour tap lines from maya_lines.json', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: const Scaffold(
          body: Center(child: MayaCompanion(size: 120, place: MayaPlace.tour)),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(MayaCompanion));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    final bubble = tester.widget<WarangSpeechBubble>(
      find.byType(WarangSpeechBubble),
    );
    expect(bubble.text, isNotEmpty);
    await tester.pump(const Duration(seconds: 3));
  });
}
