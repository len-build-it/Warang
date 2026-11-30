// FEAT-006 Phase 5: touch zones and I3 gesture reactions (REQ-004, REQ-005).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/features/maya/maya_companion.dart';
import 'package:warang/features/maya/rig/maya_painter.dart';
import 'package:warang/features/maya/rig/maya_paths.g.dart';
import 'package:warang/features/maya/rig/maya_state_machine.dart';
import 'package:warang/features/maya/rig/maya_zone.dart';

Widget _host(Widget child, {bool reduced = false}) => MaterialApp(
  theme: buildWarangTheme(Brightness.light),
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(390, 844),
      disableAnimations: reduced,
    ),
    child: Scaffold(body: Center(child: child)),
  ),
);

Future<void> _pumpFrames(
  WidgetTester tester, [
  int count = 12,
  Duration step = const Duration(milliseconds: 30),
]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(step);
  }
}

void main() {
  var now = DateTime(2026, 11, 30, 14);
  final haptics = <String>[];

  setUp(() {
    now = DateTime(2026, 11, 30, 14);
    haptics.clear();
    MayaLines.reset();
    rootBundle.evict('assets/data/maya_lines.json');
    MayaCompanionState.clock = () => now;
    MayaCompanionState.randomFactory = () => math.Random(9);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add('${call.arguments}');
          }
          return null;
        });
  });

  tearDown(() {
    MayaCompanionState.clock = DateTime.now;
    MayaCompanionState.randomFactory = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('MayaZone path hit testing (REQ-004, REQ-005)', () {
    test('resolves head, belly, wings, and camera from traced part paths', () {
      const size = Size.square(160);
      final parts = MayaFigure.partsFor(MayaPose.idle);
      for (final zone in MayaZone.values) {
        final hit = MayaZone.hitTest(
          localPosition: zone.localCenter(size),
          size: size,
          parts: parts,
        );
        expect(hit, zone, reason: 'expected ${zone.name}');
      }
    });

    test('follows the current rig pose transform and hides absent camera', () {
      const size = Size.square(160);
      final parts = MayaFigure.partsFor(MayaPose.idle);
      const turned = MayaRigPose({
        MayaPartId.rightWing: MayaPartTransform(angle: 0.5),
      });
      final movedCenter = MayaZone.rightWing.localCenter(size, pose: turned);
      expect(
        MayaZone.hitTest(
          localPosition: movedCenter,
          size: size,
          parts: parts,
          pose: turned,
        ),
        MayaZone.rightWing,
      );

      // With packedBag, camera is not in parts so camera spot is not camera.
      final bagParts = MayaFigure.partsFor(MayaPose.packedBag);
      expect(
        MayaZone.hitTest(
          localPosition: MayaZone.camera.localCenter(size),
          size: size,
          parts: bagParts,
        ),
        isNot(MayaZone.camera),
      );
    });

    test('returns null below size 56 (REQ-005)', () {
      const small = Size.square(40);
      final parts = MayaFigure.partsFor(MayaPose.idle);
      for (final zone in MayaZone.values) {
        expect(
          MayaZone.hitTest(
            localPosition: zone.localCenter(small),
            size: small,
            parts: parts,
          ),
          isNull,
        );
      }
    });
  });

  group('touch zone reactions (I3, REQ-004)', () {
    Offset globalOf(WidgetTester tester, MayaZone zone, double size) {
      final topLeft = tester.getTopLeft(find.byType(MayaCompanion));
      return topLeft + zone.localCenter(Size.square(size));
    }

    testWidgets('tapping the head plays happy squint, hop, and line', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 160, place: MayaPlace.about)),
      );
      await tester.pump();
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );

      await tester.tapAt(globalOf(tester, MayaZone.head, 160));
      await tester.pump();
      expect(state.lastTappedZone, MayaZone.head);
      expect(state.pose, MayaPose.hop);
      expect(state.stateMachine.parts, contains(MayaPartId.eyesHappy));
      expect(state.stateMachine.parts, contains(MayaPartId.beakOpen));
      expect(haptics, contains('HapticFeedbackType.lightImpact'));

      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(WarangSpeechBubble), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('tapping the belly plays giggle wiggle with eyes closed', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 160, place: MayaPlace.about)),
      );
      await tester.pump();
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );

      await tester.tapAt(globalOf(tester, MayaZone.belly, 160));
      await _pumpFrames(tester, 5, const Duration(milliseconds: 30));

      expect(state.lastTappedZone, MayaZone.belly);
      expect(state.touchReaction, MayaTouchReaction.bellyGiggle);
      expect(state.stateMachine.parts, contains(MayaPartId.eyesClosed));
      expect(state.stateMachine.parts, contains(MayaPartId.beakOpen));
      expect(state.stateMachine.rigPose[MayaPartId.cheeks].opacity, 1.0);
      expect(haptics, contains('HapticFeedbackType.lightImpact'));

      await _pumpFrames(tester, 25, const Duration(milliseconds: 30));
      expect(state.touchReaction, MayaTouchReaction.none);
    });

    testWidgets('tapping a wing waves that wing', (tester) async {
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 160, place: MayaPlace.about)),
      );
      await tester.pump();
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );

      await tester.tapAt(globalOf(tester, MayaZone.rightWing, 160));
      var maxRight = 0.0;
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        maxRight = math.max(
          maxRight,
          state.stateMachine.rigPose[MayaPartId.rightWing].angle.abs(),
        );
      }
      expect(state.lastTappedZone, MayaZone.rightWing);
      expect(maxRight, greaterThan(0.15));
      expect(haptics, contains('HapticFeedbackType.lightImpact'));

      await _pumpFrames(tester, 20, const Duration(milliseconds: 30));

      now = now.add(const Duration(seconds: 3));
      await tester.tapAt(globalOf(tester, MayaZone.leftWing, 160));
      var maxLeft = 0.0;
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        maxLeft = math.max(
          maxLeft,
          state.stateMachine.rigPose[MayaPartId.leftWing].angle.abs(),
        );
      }
      expect(state.lastTappedZone, MayaZone.leftWing);
      expect(maxLeft, greaterThan(0.15));
    });

    testWidgets('tapping the camera raises it, flashes, and says Got you!', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 160, place: MayaPlace.about)),
      );
      await tester.pump();
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );

      await tester.tapAt(globalOf(tester, MayaZone.camera, 160));
      var sawFlash = false;
      var minCameraY = 0.0;
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        if (state.stateMachine.flashOpacity > 0.2) sawFlash = true;
        minCameraY = math.min(
          minCameraY,
          state.stateMachine.rigPose[MayaPartId.camera].offset.dy,
        );
      }

      expect(state.lastTappedZone, MayaZone.camera);
      expect(haptics, contains('HapticFeedbackType.mediumImpact'));
      expect(sawFlash, isTrue);
      expect(minCameraY, lessThan(-4.0));
      expect(find.text('Got you!'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('five camera taps in a minute make the sixth calmer', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 160, place: MayaPlace.about)),
      );
      await tester.pump();
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );
      final camPos = globalOf(tester, MayaZone.camera, 160);

      for (var tap = 0; tap < 6; tap++) {
        now = now.add(const Duration(seconds: 3));
        await tester.tapAt(camPos);
        await tester.pump(const Duration(milliseconds: 100));
        if (tap < 5) {
          // Let the speech bubble's hold timer and fade-out finish cleanly.
          await tester.pump(const Duration(seconds: 3));
          await tester.pump(const Duration(milliseconds: 400));
        }
      }
      expect(state.stateMachine.calm, isTrue);
      expect(find.text('Got you!'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('below size 56 only whole-body tap plays (REQ-005)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 40, place: MayaPlace.settings)),
      );
      await tester.pump();
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );

      // Tap where the belly and camera would be on a larger Gala.
      await tester.tapAt(globalOf(tester, MayaZone.belly, 40));
      await tester.pump();
      expect(state.lastTappedZone, isNull);
      expect(state.pose, MayaPose.hop);
      expect(state.touchReaction, MayaTouchReaction.none);

      await tester.pump(const Duration(seconds: 3));
      now = now.add(const Duration(seconds: 3));

      await tester.tapAt(globalOf(tester, MayaZone.camera, 40));
      await tester.pump();
      expect(state.lastTappedZone, isNull);
      expect(state.pose, MayaPose.hop);
      expect(state.touchReaction, MayaTouchReaction.none);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('stroke, drag flap, and fast flick (I3)', () {
    testWidgets('slow stroke closes eyes, fluffs feathers, caps ticks at 3', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 160, place: MayaPlace.about)),
      );
      await tester.pump();
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );
      final topLeft = tester.getTopLeft(find.byType(MayaCompanion));
      final start = topLeft + const Offset(40, 60);

      final gesture = await tester.startGesture(start);
      // Gentle stroke inside Gala's box (~100 px/s, well under 280 px/s).
      for (var step = 0; step < 24; step++) {
        await gesture.moveBy(
          const Offset(4, 0),
          timeStamp: Duration(milliseconds: (step + 1) * 40),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }

      expect(state.touchReaction, MayaTouchReaction.slowStroke);
      expect(state.stateMachine.parts, contains(MayaPartId.eyesClosed));
      expect(
        state.stateMachine.rigPose[MayaPartId.body].scale,
        greaterThan(1.03),
      );
      final selectionClicks = haptics
          .where((h) => h == 'HapticFeedbackType.selectionClick')
          .length;
      expect(selectionClicks, inInclusiveRange(1, 3));

      await gesture.up();
      await _pumpFrames(tester, 20, const Duration(milliseconds: 30));
      expect(state.touchReaction, MayaTouchReaction.none);
    });

    testWidgets('drag flaps wings while held and squashes on landing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 160, place: MayaPlace.about)),
      );
      await tester.pump();
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );
      final center = tester.getCenter(find.byType(MayaCompanion));

      final gesture = await tester.startGesture(center);
      // Fast enough to enter drag immediately, then hold steady before release
      // so release velocity is low (normal drag, not fast flick).
      await gesture.moveBy(
        const Offset(30, 0),
        timeStamp: const Duration(milliseconds: 16),
      );
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(
        const Offset(30, 0),
        timeStamp: const Duration(milliseconds: 32),
      );
      await tester.pump(const Duration(milliseconds: 16));

      expect(state.stateMachine.isDragging, isTrue);
      var maxWingFlap = 0.0;
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        maxWingFlap = math.max(
          maxWingFlap,
          state.stateMachine.rigPose[MayaPartId.rightWing].angle.abs(),
        );
      }
      expect(maxWingFlap, greaterThan(0.1));

      await gesture.up();
      var sawSquash = false;
      for (var i = 0; i < 35; i++) {
        await tester.pump(const Duration(milliseconds: 25));
        final body = state.stateMachine.rigPose[MayaPartId.body];
        if (body.effectiveScaleX > body.effectiveScaleY + 0.02) {
          sawSquash = true;
        }
      }
      expect(state.stateMachine.isDragging, isFalse);
      expect(sawSquash, isTrue);
    });

    testWidgets('fast flick flutters a short loop inside its own box', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MayaCompanion(size: 160, place: MayaPlace.about)),
      );
      await tester.pump();
      final state = tester.state<MayaCompanionState>(
        find.byType(MayaCompanion),
      );

      await tester.fling(
        find.byType(MayaCompanion),
        const Offset(80, -30),
        1200,
      );
      await tester.pump(const Duration(milliseconds: 30));
      expect(state.touchReaction, MayaTouchReaction.fastFlick);

      var maxOffset = 0.0;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        final off = state.stateMachine.rigPose[MayaPartId.body].offset;
        maxOffset = math.max(maxOffset, off.distance);
        // Loop stays bounded strictly inside Gala's own box.
        expect(off.dx.abs(), lessThanOrEqualTo(30.0));
        expect(off.dy.abs(), lessThanOrEqualTo(35.0));
      }
      expect(maxOffset, greaterThan(8.0));

      // Lands back on its spot.
      await _pumpFrames(tester, 20, const Duration(milliseconds: 30));
      expect(state.touchReaction, MayaTouchReaction.none);
    });
  });
}
