// A style test for the showcase look: the real Warang app inside a 3D phone
// on a warm stage, capturing a cafe visit and earning the Kape lover stamp.
// Run manually:
//
//   flutter test tool/ad/ad_style_test.dart --dart-define=AD_MODE=probe
//   flutter test tool/ad/ad_style_test.dart --dart-define=AD_MODE=render
//
// Output: build/ad/style/ (probe PNGs, or ad-style-test.mp4 at 1080x1920).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/app/app.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/features/map/warang_map.dart';

import 'ad_kit.dart';
import 'showcase.dart';

const _mode = String.fromEnvironment('AD_MODE', defaultValue: 'probe');
final _until = double.tryParse(const String.fromEnvironment('AD_UNTIL'));

const _fps = 30;
const _end = 14.9;

// ------------------------------------------------------------ the shots

/// Off stage below, turned away.
final _offstage = PhonePose(
  center: const Offset(0, 760),
  scale: .92,
  tiltX: degrees(20),
  tiltY: degrees(-26),
  roll: degrees(4),
);

final _poses = PoseTrack(_offstage, [
  // Shot 1: the phone rises in, turned left, for the capture.
  PoseMove(
    .15,
    PhonePose(
      center: const Offset(0, 78),
      tiltX: degrees(10),
      tiltY: degrees(-22),
      roll: degrees(1.5),
    ),
  ),
  // Shot 2: the pin lands; the phone swings right and comes closer.
  PoseMove(
    4.75,
    PhonePose(
      center: const Offset(0, 96),
      scale: 1.08,
      tiltX: degrees(8),
      tiltY: degrees(20),
      roll: degrees(-1.5),
    ),
  ),
  // Shot 3: the stamp; the camera pushes in on the top of the screen.
  PoseMove(
    10.05,
    PhonePose(
      center: const Offset(0, 110),
      scale: 1.2,
      tiltX: degrees(5),
      tiltY: degrees(-8),
    ),
  ),
]);

final _stageCuts = [
  StageCut(4.75, StageLook.day(WarangKeepsake.amber)),
  StageCut(
    10.05,
    StageLook.day(WarangKeepsake.santan),
    origin: const Offset(0, 160),
  ),
];

const _bursts = [
  Burst(4.77, Offset(0, 90), seed: 3),
  Burst(
    10.1,
    Offset(0, 120),
    tones: [
      WarangKeepsake.santan,
      WarangKeepsake.amber,
      WarangKeepsake.gumamela,
    ],
    count: 48,
    seed: 7,
  ),
];

const _phrases = [
  Phrase('Isang tap lang.', 1.7, 4.3, highlight: {1}),
  Phrase('Naka-pin agad.', 5.6, 8.0, highlight: {0}),
  Phrase(
    'Kape lover ka na!',
    11.15,
    14.2,
    highlight: {0, 1},
    tone: WarangKeepsake.santan,
  ),
];

// ------------------------------------------------------------ the stage

class _Showcase extends StatelessWidget {
  const _Showcase({required this.time, required this.app});
  final ValueNotifier<double> time;
  final Widget app;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: time,
    child: app,
    builder: (context, t, app) {
      final pose = _poses.at(t);
      final look = stageLookAt(t, StageLook.night, _stageCuts);
      return Stack(
        fit: StackFit.expand,
        children: [
          StageBackdrop(t: t, first: StageLook.night, cuts: _stageCuts),
          IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (final burst in _bursts) BurstView(burst: burst, t: t),
              ],
            ),
          ),
          PhoneShadow(pose: pose, look: look),
          ShowcasePhone(pose: pose, app: app!),
          IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (final phrase in _phrases)
                  if (t >= phrase.start && t < phrase.end + .2)
                    PhraseView(phrase: phrase, t: t, look: look),
              ],
            ),
          ),
        ],
      );
    },
  );
}

void main() {
  testWidgets('AD style test', (tester) async {
    final problems = phraseProblems(_phrases);
    if (problems.isNotEmpty) fail('Pacing rules broken:\n$problems');

    final world = (await tester.runAsync(AdWorld.create))!;
    final target = world.target;

    tester.view.physicalSize = showcaseStage * showcasePixelRatio;
    tester.view.devicePixelRatio = showcasePixelRatio;
    addTearDown(tester.view.reset);

    final time = ValueNotifier<double>(0);
    final boundary = GlobalKey();
    final theme = buildWarangTheme(Brightness.light);
    await tester.pumpWidget(
      ProviderScope(
        overrides: world.overrides,
        child: RepaintBoundary(
          key: boundary,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Theme(
              data: theme,
              child: Material(
                type: MaterialType.transparency,
                child: _Showcase(
                  time: time,
                  app: Builder(
                    // The app sees a phone, not the stage.
                    builder: (context) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        size: phoneScreen,
                        padding: phoneSafeArea,
                        viewPadding: phoneSafeArea,
                      ),
                      child: MaterialApp(
                        debugShowCheckedModeBanner: false,
                        theme: theme,
                        themeMode: ThemeMode.light,
                        home: const WarangHome(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Future<void> settle([int rounds = 12]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    WarangMapSurfaceState map() =>
        tester.state<WarangMapSurfaceState>(find.byType(WarangMapSurface));

    await settle(20);
    // The person has just arrived at the cafe.
    map().moveToCoordinate(target.latitude, target.longitude, 15.5);
    await settle(20);

    TestGesture? held;
    Future<void> pressDown(Finder finder) async {
      held = await tester.startGesture(tester.getCenter(finder.first));
    }

    Future<void> release() async {
      await held?.up();
      held = null;
    }

    Future<void> wait(int ms) =>
        tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));

    final beats = <Beat>[
      // Shot 1: capture.
      Beat(.9, () => pressDown(find.byType(WarangCaptureButton))),
      Beat(1.0, release),
      Beat(1.15, () => wait(400)),
      Beat(2.7, () async {
        final chip = find.textContaining('At ');
        if (chip.evaluate().isNotEmpty) await pressDown(chip);
      }),
      Beat(2.8, release),
      Beat(3.5, () => pressDown(find.text('Save'))),
      Beat(3.6, release),
      Beat(3.7, () => wait(600)),
      // Shot 3: the You sheet, then the new stamp.
      Beat(8.2, () => pressDown(find.byTooltip('You'))),
      Beat(8.3, release),
      Beat(9.4, () => pressDown(find.bySemanticsLabel(RegExp('^Kape lover')))),
      Beat(9.5, release),
    ];

    final sink = await tester.runAsync(
      () => FrameSink.open(
        'build/ad/style',
        _fps,
        probe: _mode == 'probe',
        fileName: 'ad-style-test.mp4',
      ),
    );
    final frames = ((_until ?? _end) * _fps).round();
    for (var frame = 0; frame < frames; frame++) {
      final t = frame / _fps;
      time.value = t;
      for (final beat in beats) {
        if (!beat.done && t >= beat.time) {
          beat.done = true;
          await beat.run();
        }
      }
      await tester.pump(Duration(microseconds: (1e6 / _fps).round()));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 4));
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: showcasePixelRatio);
        await sink!.add(image, frame, _fps);
        image.dispose();
      });
    }
    stdout.writeln('AD style test: $frames frames');
    await tester.runAsync(() => sink!.close());
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await tester.runAsync(world.close);
  });
}
