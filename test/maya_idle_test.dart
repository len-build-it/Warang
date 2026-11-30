// FEAT-006 Phase 3: idle life, reduced motion, and ticker lifecycle
// (REQ-002, REQ-006, REQ-007).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/app/theme/palette.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/features/maya/maya_companion.dart';
import 'package:warang/features/maya/rig/maya_painter.dart';
import 'package:warang/features/maya/rig/maya_paths.g.dart';
import 'package:warang/features/maya/rig/maya_state_machine.dart';

Widget _host(
  Widget child, {
  bool reduced = false,
  Brightness brightness = Brightness.light,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: buildWarangTheme(brightness),
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(390, 844),
      disableAnimations: reduced,
    ),
    child: Scaffold(body: Center(child: child)),
  ),
);

Future<void> _pumpSteps(
  WidgetTester tester,
  int steps, [
  Duration step = const Duration(milliseconds: 50),
]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(step);
  }
}

void main() {
  setUp(() {
    MayaCompanionState.clock = () => DateTime(2026, 6, 15, 12, 0);
    MayaCompanionState.resetMorningStretch();
  });

  tearDown(() {
    MayaCompanionState.clock = DateTime.now;
    MayaCompanionState.resetMorningStretch();
    MayaCompanionState.randomFactory = null;
  });

  group('breathing and blinking (REQ-002)', () {
    testWidgets('breathes on a 3 s cycle with belly and W following', (
      tester,
    ) async {
      MayaCompanionState.randomFactory = () => math.Random(7);
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 120, place: MayaPlace.about)),
      );
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );
      final machine = state.stateMachine;

      // Initial frame: breath starts at rest (0.0).
      expect(machine.breathValue, closeTo(0.0, 0.01));

      // Advance 1.5 s (half cycle): peak inhale (~1.5% body scale, belly + W).
      await _pumpSteps(tester, 30, const Duration(milliseconds: 50));
      expect(machine.breathValue, closeTo(1.0, 0.05));
      expect(machine.rigPose[MayaPartId.body].scale, closeTo(1.015, 0.002));
      expect(machine.rigPose[MayaPartId.belly].scale, greaterThan(1.005));
      expect(
        machine.rigPose[MayaPartId.bellyW].scale,
        closeTo(machine.rigPose[MayaPartId.belly].scale, 1e-6),
      );

      // Advance another 1.5 s (full 3.0 s cycle): back to exhale rest.
      await _pumpSteps(tester, 30, const Duration(milliseconds: 50));
      expect(machine.breathValue, closeTo(0.0, 0.05));
      expect(machine.rigPose[MayaPartId.body].scale, closeTo(1.0, 0.002));
    });

    testWidgets('blinks at least once in 6 s by crossfading open and closed', (
      tester,
    ) async {
      MayaCompanionState.randomFactory = () => math.Random(1);
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 120, place: MayaPlace.about)),
      );
      final machine = tester
          .state<MayaCompanionState>(find.byType(MayaCompanion))
          .stateMachine;

      var sawCrossfade = false;
      var sawClosed = false;
      // 300 steps x 20 ms = 6.0 s.
      for (var i = 0; i < 300; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        final p = machine.blinkProgress;
        if (p > 0.05 && p < 0.95) {
          sawCrossfade = true;
          expect(
            machine.parts,
            containsAll([MayaPartId.eyesOpen, MayaPartId.eyesClosed]),
          );
          expect(
            machine.rigPose[MayaPartId.eyesOpen].opacity +
                machine.rigPose[MayaPartId.eyesClosed].opacity,
            closeTo(1.0, 0.01),
          );
        }
        if (p >= 0.95) {
          sawClosed = true;
          expect(machine.parts, contains(MayaPartId.eyesClosed));
        }
      }
      expect(machine.blinkCount, greaterThanOrEqualTo(1));
      expect(sawCrossfade, isTrue);
      expect(sawClosed, isTrue);
    });
  });

  group('ambient idle behaviours (I1)', () {
    test('glances within 12 s and eases eyes and head back to centre', () {
      final machine = MayaStateMachine(random: math.Random(3));
      var sawGlance = false;
      var maxEyeShift = 0.0;
      var maxHeadAngle = 0.0;

      // Advance 13 s in 50 ms steps.
      for (var i = 0; i < 260; i++) {
        machine.advance(const Duration(milliseconds: 50));
        if (machine.isGlancing) sawGlance = true;
        final eyeOffset = machine.rigPose[MayaPartId.eyesOpen].offset;
        maxEyeShift = math.max(maxEyeShift, eyeOffset.distance);
        maxHeadAngle = math.max(
          maxHeadAngle,
          machine.rigPose[MayaPartId.head].angle.abs(),
        );
      }
      expect(sawGlance, isTrue);
      expect(maxEyeShift, greaterThan(1.0));
      expect(maxEyeShift, lessThanOrEqualTo(7.0));
      expect(maxHeadAngle, greaterThan(0.01));

      // Keep stepping until the glance ends and settles near centre.
      for (var i = 0; i < 60 && machine.isGlancing; i++) {
        machine.advance(const Duration(milliseconds: 50));
      }
      for (var i = 0; i < 40; i++) {
        machine.advance(const Duration(milliseconds: 50));
      }
      expect(machine.look.distance, lessThan(0.05));
    });

    test('flicks tail and ruffles feathers during idle', () {
      final machine = MayaStateMachine(random: math.Random(11));
      var sawTailFlick = false;
      var sawRuffle = false;
      var maxTailAngle = 0.0;
      var maxWingAngle = 0.0;

      // Advance 44 s (before the 45 s preen threshold) in 50 ms steps.
      for (var i = 0; i < 880; i++) {
        machine.advance(const Duration(milliseconds: 50));
        if (machine.isTailFlicking) {
          sawTailFlick = true;
          maxTailAngle = math.max(
            maxTailAngle,
            machine.rigPose[MayaPartId.tail].angle.abs(),
          );
        }
        if (machine.isRuffling) {
          sawRuffle = true;
          maxWingAngle = math.max(
            maxWingAngle,
            machine.rigPose[MayaPartId.rightWing].angle.abs(),
          );
        }
      }
      expect(sawTailFlick, isTrue);
      expect(sawRuffle, isTrue);
      expect(maxTailAngle, greaterThan(0.05));
      expect(maxWingAngle, greaterThan(0.04));
    });

    test('preens once after 45 s without touch, then waits for next touch', () {
      final machine = MayaStateMachine(random: math.Random(5));

      // 44.5 s: no preen yet.
      for (var i = 0; i < 890; i++) {
        machine.advance(const Duration(milliseconds: 50));
      }
      expect(machine.preenCount, 0);

      // Cross 45 s: preens once.
      var sawPreening = false;
      var sawClosedEyes = false;
      for (var i = 0; i < 40; i++) {
        machine.advance(const Duration(milliseconds: 50));
        if (machine.isPreening) {
          sawPreening = true;
          if (machine.parts.contains(MayaPartId.eyesClosed)) {
            sawClosedEyes = true;
          }
        }
      }
      expect(sawPreening, isTrue);
      expect(sawClosedEyes, isTrue);
      expect(machine.preenCount, 1);

      // Another 60 s with no touch: does NOT repeat.
      for (var i = 0; i < 1200; i++) {
        machine.advance(const Duration(milliseconds: 50));
      }
      expect(machine.preenCount, 1);

      // Touch resets the preen timer; another 46 s triggers preening again.
      machine.notifyTouch();
      for (var i = 0; i < 920; i++) {
        machine.advance(const Duration(milliseconds: 50));
      }
      expect(machine.preenCount, 2);
    });
  });

  group('reduced motion and ticker lifecycle (REQ-006, REQ-007)', () {
    testWidgets('reduced motion matches the exact rest golden and stops tick', (
      tester,
    ) async {
      // Compare against the existing Phase 2 rest_120_light.png golden.
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = const Size(120 * 2 + 24, 120 + 16) * 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildWarangTheme(Brightness.light),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(120 * 2 + 24, 120 + 16),
              devicePixelRatio: 3,
              disableAnimations: true,
            ),
            child: ColoredBox(
              color: WarangColors.lightSurface,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MayaCompanion(
                      size: 120,
                      place: MayaPlace.about,
                      float: true,
                    ),
                    const SizedBox(width: 8),
                    ClipOval(
                      child: ColoredBox(
                        color: WarangKeepsake.amber.fill,
                        child: const MayaHead(size: 120),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );
      expect(state.isTicking, isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(state.stateMachine.rigPose, MayaRigPose.rest);
      expect(state.stateMachine.parts, MayaFigure.partsFor(MayaPose.idle));

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/maya_rig/rest_120_light.png'),
      );
    });

    testWidgets('ticker stops when TickerMode is off (REQ-007)', (
      tester,
    ) async {
      final enabled = ValueNotifier<bool>(true);
      addTearDown(enabled.dispose);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildWarangTheme(Brightness.light),
          home: ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder: (context, active, child) =>
                TickerMode(enabled: active, child: child!),
            child: const Scaffold(
              body: Center(
                child: MayaCompanion(size: 120, place: MayaPlace.about),
              ),
            ),
          ),
        ),
      );
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );
      expect(state.isTicking, isTrue);

      enabled.value = false;
      // Pump once for the rebuild and once to flush any frame already queued.
      await tester.pump();
      await tester.pump();
      expect(state.isTicking, isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);

      // Re-enabling TickerMode resumes ticking cleanly.
      enabled.value = true;
      await tester.pump();
      expect(state.isTicking, isTrue);
    });

    testWidgets('ticker stops when the app is paused (REQ-007)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 120, place: MayaPlace.about)),
      );
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );
      expect(state.isTicking, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(state.isTicking, isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(state.isTicking, isTrue);
    });
  });
}
