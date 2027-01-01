// FEAT-006 Phase 6: screen hooks, Gala name, and I2/I4 moments (REQ-003).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warang/app/app.dart';
import 'package:warang/app/app_state.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/repository.dart';
import 'package:warang/features/home_tab/home_tab_screen.dart';
import 'package:warang/features/maya/maya_companion.dart';
import 'package:warang/features/maya/rig/maya_paths.g.dart';
import 'package:warang/features/maya/rig/maya_state_machine.dart';
import 'package:warang/features/onboarding/onboarding_screen.dart';
import 'package:warang/features/search/search_tab_screen.dart';
import 'package:warang/features/settings/about_screen.dart';

Future<void> _pumpFrames(
  WidgetTester tester, [
  int count = 15,
  Duration step = const Duration(milliseconds: 30),
]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(step);
  }
}

void main() {
  late WarangDatabase database;
  late WarangRepository repository;
  var now = DateTime(2026, 11, 30, 14);

  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    now = DateTime(2026, 11, 30, 14);
    MayaLines.reset();
    rootBundle.evict('assets/data/maya_lines.json');
    MayaCompanionState.clock = () => now;
    MayaCompanionState.randomFactory = () => math.Random(17);
    MayaCompanionState.resetMorningStretch();
    database = WarangDatabase.memory();
    repository = WarangRepository(database);
    await repository.initialize();
  });

  tearDown(() async {
    MayaCompanionState.clock = DateTime.now;
    MayaCompanionState.randomFactory = null;
    MayaCompanionState.resetMorningStretch();
    repository.dispose();
    await database.close();
  });

  Widget host(Widget child, {DateTime Function()? clock}) => ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(repository),
      if (clock != null) clockProvider.overrideWithValue(clock),
    ],
    child: MaterialApp(theme: buildWarangTheme(Brightness.light), home: child),
  );

  testWidgets('first run tracks name caret and greets after Start (I2)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(const OnboardingScreen()));
    await tester.pump();
    final state = tester.state<MayaCompanionState>(find.byType(MayaCompanion));

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'L');
    await _pumpFrames(tester, 20);
    final leftLook = state.gaze.dx;

    await tester.enterText(find.byType(TextField), 'Lenard Angelo Olajay');
    await _pumpFrames(tester, 25);
    final rightLook = state.gaze.dx;
    expect(rightLook, greaterThan(leftLook));

    await tester.tap(find.text('Start'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.text('Nice to meet you, Lenard Angelo Olajay!'),
      findsOneWidget,
    );
    expect(state.pose, MayaPose.hop);

    // Wait for the greeting beat to finish and persist the name.
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(repository.profile.name, 'Lenard Angelo Olajay');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Search sweeps binoculars while typing and lowers afterwards', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(const SearchTabScreen()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.enterText(find.byType(TextField), 'palawan');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 50));

    final state = tester.state<MayaCompanionState>(find.byType(MayaCompanion));
    expect(state.stateMachine.isSearching, isTrue);

    var minX = 0.0;
    var maxX = 0.0;
    for (var i = 0; i < 22; i++) {
      await tester.pump(const Duration(milliseconds: 35));
      final dx =
          state.stateMachine.rigPose[MayaPartId.propBinoculars].offset.dx;
      minX = math.min(minX, dx);
      maxX = math.max(maxX, dx);
    }
    expect(maxX - minX, greaterThan(4.0));

    // After typing stops, Gala lowers the binoculars and reveals eyesOpen.
    await tester.pump(const Duration(milliseconds: 400));
    await _pumpFrames(tester, 25, const Duration(milliseconds: 30));
    expect(state.stateMachine.isSearching, isFalse);
    expect(state.stateMachine.binocularsLowered, isTrue);
    expect(state.stateMachine.binocularsLowerProgress, greaterThan(0.7));
    expect(
      state.stateMachine.parts,
      allOf(
        contains(MayaPartId.eyesOpen),
        contains(MayaPartId.propBinocularsHeld),
        contains(MayaPartId.leftWing),
        isNot(contains(MayaPartId.propBinoculars)),
        isNot(contains(MayaPartId.wingRaised)),
      ),
    );
  });

  testWidgets('Trips shelf leans on scroll and nods at a new trip card (I2)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await repository.addTrip('Aklan', null, null, null);
      await repository.addTrip('Iloilo', null, null, null);
      await repository.addTrip('Bohol', null, null, null);
    });
    await tester.pumpWidget(
      host(const HomeTabScreen(), clock: () => DateTime(2026, 11, 30, 14)),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final state = tester.state<MayaCompanionState>(find.byType(MayaCompanion));

    // Scroll the shelf: perched Gala leans and flaps once to keep balance.
    await tester.drag(find.byType(ListView), const Offset(0, -140));
    await tester.pump(const Duration(milliseconds: 50));
    expect(state.touchReaction, MayaTouchReaction.balanceLean);

    // Let balance lean settle.
    await _pumpFrames(tester, 25, const Duration(milliseconds: 30));
    expect(state.touchReaction, MayaTouchReaction.none);

    // Add a new trip card: Gala looks toward it and nods.
    await tester.runAsync(() => repository.addTrip('Cebu', null, null, null));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(state.touchReaction, MayaTouchReaction.newCardNod);
    await _pumpFrames(tester, 30, const Duration(milliseconds: 30));
    expect(state.touchReaction, MayaTouchReaction.none);
  });

  testWidgets('morning stretch plays once per day between 05:00 and 09:00', (
    tester,
  ) async {
    now = DateTime(2026, 11, 30, 7, 15);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: const Scaffold(
          body: Center(child: MayaCompanion(size: 120, place: MayaPlace.about)),
        ),
      ),
    );
    // First tick starts the ticker; advance several frames to reach peak stretch.
    await _pumpFrames(tester, 10, const Duration(milliseconds: 40));
    final first = tester.state<MayaCompanionState>(find.byType(MayaCompanion));
    expect(first.touchReaction, MayaTouchReaction.morningStretch);
    expect(
      first.stateMachine.rigPose[MayaPartId.rightWing].angle.abs(),
      greaterThan(0.1),
    );

    // Second view the same morning does not repeat.
    now = DateTime(2026, 11, 30, 8, 30);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: const Scaffold(
          body: Center(child: MayaCompanion(size: 120, place: MayaPlace.about)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final second = tester.state<MayaCompanionState>(find.byType(MayaCompanion));
    expect(second.touchReaction, MayaTouchReaction.none);

    // Next morning stretches once again.
    now = DateTime(2026, 12, 1, 6, 30);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: const Scaffold(
          body: Center(child: MayaCompanion(size: 120, place: MayaPlace.about)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final nextDay = tester.state<MayaCompanionState>(
      find.byType(MayaCompanion),
    );
    expect(nextDay.touchReaction, MayaTouchReaction.morningStretch);
  });

  testWidgets('About wordmark tap makes Gala say Warang! Let\'s go! (I4)', (
    tester,
  ) async {
    await tester.pumpWidget(host(const AboutScreen()));
    await tester.pump();
    final state = tester.state<MayaCompanionState>(find.byType(MayaCompanion));

    await tester.tap(find.text('Warang'));
    await tester.pump();
    expect(state.pose, MayaPose.hop);
    expect(find.byType(WarangSpeechBubble), findsOneWidget);
    expect(find.text("Warang! Let's go!"), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('milestone cheer flaps wings while keeping the party hat (I4)', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: const Scaffold(
          body: Center(
            child: MayaCompanion(
              size: 48,
              place: MayaPlace.milestone,
              pose: MayaPose.cheer,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final state = tester.state<MayaCompanionState>(find.byType(MayaCompanion));

    var maxRight = 0.0;
    var maxLeft = 0.0;
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      maxRight = math.max(
        maxRight,
        state.stateMachine.rigPose[MayaPartId.rightWing].angle.abs(),
      );
      maxLeft = math.max(
        maxLeft,
        state.stateMachine.rigPose[MayaPartId.leftWing].angle.abs(),
      );
    }
    expect(maxRight, greaterThan(0.15));
    expect(maxLeft, greaterThan(0.15));
    expect(state.stateMachine.parts, contains(MayaPartId.propPartyHat));
    expect(state.stateMachine.parts, contains(MayaPartId.eyesHappy));
  });

  test('maya_lines.json uses the name Gala (Q-3)', () async {
    final lines = await MayaLines.load(rootBundle);
    expect(lines['firstRun']!.any((line) => line.contains('Gala')), isTrue);
    expect(lines['about']!.any((line) => line.contains('Gala')), isTrue);
    expect(lines['tour']!.any((line) => line.contains('Gala')), isTrue);
  });
}
