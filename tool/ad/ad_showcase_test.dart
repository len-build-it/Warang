// AD-001 showcase cut: a 30 second vertical ad of the real Warang app in a
// flat phone on warm stages, with an intro, short phrases, and an end card.
// Run manually:
//
//   flutter test tool/ad/ad_showcase_test.dart --dart-define=AD_MODE=probe
//   flutter test tool/ad/ad_showcase_test.dart --dart-define=AD_MODE=render
//
// Output: build/ad/showcase/ (probe PNGs, or ad-001-showcase.mp4 at
// 1080x1920). Every phrase passes the AD-001 reading-time rules before a
// frame is drawn.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:warang/app/app.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/features/map/warang_map.dart';

import 'ad_kit.dart';
import 'showcase.dart';

const _mode = String.fromEnvironment('AD_MODE', defaultValue: 'probe');
final _until = double.tryParse(const String.fromEnvironment('AD_UNTIL'));

const _fps = 30;

/// What the person types into place search, one letter at a time.
const _query = 'cafe';

/// Where the zoom out comes to rest: Panay and its neighbours.
const _finalCenter = LatLng(11.0, 122.85);
const _finalZoom = 6.9;

// ------------------------------------------------------------ timeline

/// Scene starts, in seconds. Each scene is act, settle, then read: the app
/// moves first, then a phrase lands over a still phone and is held.
abstract final class _T {
  // Intro: Gala, the wordmark, then the tagline.
  static const gala = .4;
  static const wordmark = 1.0;
  static const introOut = 4.75;

  // The phone rises on the map of earlier visits.
  static const phoneIn = 5.0;

  // Place search.
  static const search = 8.75;

  // Capture at the cafe, and the pin landing.
  static const capture = 13.4;
  static const save = 16.7;
  static const pinLands = 17.75;

  // The You sheet and the new stamp.
  static const you = 19.5;
  static const stamp = 20.7;
  static const stampShown = 21.3;

  // Three phones: the map zooms out between two earlier screens.
  static const trio = 25.4;
  static const zoom = 26.1;
  static const zoomSeconds = 3.2;

  // End card.
  static const phonesOut = 30.3;
  static const endCard = 30.7;
  static const end = 34.4;
}

const _phrases = [
  Phrase('Mapa ng lakad mo.', 1.7, 4.6, top: 670, highlight: {0}),
  Phrase('Saan tayo nag-kape noon?', 5.6, 8.5, highlight: {2}),
  Phrase('Hanapin, kahit offline.', 10.3, 12.8, highlight: {2}),
  Phrase('Isang tap lang.', 14.1, 16.6, highlight: {1}),
  Phrase(
    'Kape lover ka na!',
    22.3,
    25.2,
    highlight: {0, 1},
    tone: WarangKeepsake.santan,
  ),
  Phrase('Tara, gala!', 32.0, _T.end - .2, top: 670, highlight: {1}),
];

/// The phone's place: flat and facing front, like a store listing.
const _rest = PhonePose(center: Offset(0, 96));
const _below = PhonePose(center: Offset(0, 1000));

final _poses = PoseTrack(_below, [
  const PoseMove(_T.phoneIn, _rest),
  const PoseMove(
    _T.trio,
    PhonePose(center: Offset(0, 60), scale: .72),
    spring: WarangMotion.slide,
  ),
  const PoseMove(_T.phonesOut, _below, spring: WarangMotion.slide),
]);

final _stageCuts = [
  StageCut(_T.pinLands, StageLook.day(WarangKeepsake.amber)),
  StageCut(
    _T.stampShown,
    StageLook.day(WarangKeepsake.santan),
    origin: const Offset(0, 120),
  ),
  StageCut(_T.trio, StageLook.day(WarangKeepsake.dagat)),
  StageCut(_T.phonesOut, StageLook.day(WarangKeepsake.amber)),
];

const _bursts = [
  Burst(_T.pinLands + .02, Offset(0, 100), seed: 3),
  Burst(
    _T.stampShown + .05,
    Offset(0, 120),
    tones: [
      WarangKeepsake.santan,
      WarangKeepsake.amber,
      WarangKeepsake.gumamela,
    ],
    count: 48,
    seed: 7,
  ),
  Burst(_T.endCard + .55, Offset(0, -110), count: 40, seed: 11),
];

// ------------------------------------------------------------ the stage

class _Showcase extends StatelessWidget {
  const _Showcase({
    required this.time,
    required this.app,
    required this.leftShot,
    required this.rightShot,
  });

  final ValueNotifier<double> time;
  final Widget app;
  final ValueNotifier<ui.Image?> leftShot;
  final ValueNotifier<ui.Image?> rightShot;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: time,
    child: app,
    builder: (context, t, app) {
      final pose = _poses.at(t);
      final look = stageLookAt(t, StageLook.day(WarangKeepsake.amber), [
        ..._stageCuts,
      ]);
      final trio = t >= _T.trio && t < _T.phonesOut + 1;
      Widget side(ValueNotifier<ui.Image?> shot, double side) {
        final sidePose = _side(t, side);
        return ShowcasePhone(
          pose: sidePose,
          app: ValueListenableBuilder<ui.Image?>(
            valueListenable: shot,
            builder: (context, image, _) => image == null
                ? const ColoredBox(color: WarangColors.lightGround)
                : RawImage(image: image, fit: BoxFit.cover),
          ),
        );
      }

      return Stack(
        fit: StackFit.expand,
        children: [
          StageBackdrop(
            t: t,
            first: StageLook.day(WarangKeepsake.amber),
            cuts: _stageCuts,
          ),
          IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (final burst in _bursts) BurstView(burst: burst, t: t),
              ],
            ),
          ),
          if (trio) ...[
            IgnorePointer(child: side(leftShot, -1)),
            IgnorePointer(child: side(rightShot, 1)),
          ],
          PhoneShadow(pose: pose, look: look),
          ShowcasePhone(pose: pose, app: app!),
          IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (t < _T.introOut + .3)
                  _Brand(t: t, start: 0, leave: _T.introOut),
                if (t >= _T.endCard) _Brand(t: t, start: _T.endCard - .4),
                for (final phrase in _phrases)
                  if (t >= phrase.start && t < phrase.end + .2)
                    PhraseView(phrase: phrase, t: t, look: look),
                if (t >= _T.phoneIn && t < _T.phonesOut) const _OsmCredit(),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// The side phones slide in from the edges, then drop out with the rest.
PhonePose _side(double t, double side) =>
    PoseTrack(PhonePose(center: Offset(side * 560, 80), scale: .6), [
      PoseMove(
        _T.trio + .15,
        PhonePose(center: Offset(side * 212, 80), scale: .6),
        spring: WarangMotion.slide,
      ),
      PoseMove(
        _T.phonesOut,
        PhonePose(center: Offset(side * 212, 1000), scale: .6),
        spring: WarangMotion.slide,
      ),
    ]).at(t);

/// Gala in an amber clay disc, then the wordmark: the intro and end card.
class _Brand extends StatelessWidget {
  const _Brand({required this.t, required this.start, this.leave});

  final double t;
  final double start;

  /// When the brand fades out, if it does.
  final double? leave;

  @override
  Widget build(BuildContext context) {
    double pop(double at) {
      final age = t - at;
      return age <= 0 ? 0 : WarangMotion.pop.simulate(0, 1).x(age);
    }

    final gala = pop(start + _T.gala);
    final word = pop(start + _T.wordmark);
    final fade = WarangMotion.fade.inMilliseconds / 1000;
    final opacity = leave == null
        ? 1.0
        : (1 - (t - leave!) / fade).clamp(0.0, 1.0);
    return Positioned(
      left: 0,
      right: 0,
      top: 290,
      child: Opacity(
        opacity: opacity,
        child: Column(
          children: [
            Opacity(
              opacity: gala.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: .6 + .4 * gala,
                child: ClaySurface(
                  depth: ClayDepth.clay3,
                  tone: WarangKeepsake.amber,
                  circle: true,
                  child: SizedBox.square(
                    dimension: 184,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Image.asset('assets/maya/body.png'),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 34),
            Opacity(
              opacity: word.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, 16 * (1 - word)),
                child: Text(
                  'Warang',
                  style: WarangType.wordmark.copyWith(
                    fontSize: 84,
                    color: WarangColors.lightInk,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// OpenStreetMap's credit, required wherever the map shows.
class _OsmCredit extends StatelessWidget {
  const _OsmCredit();

  @override
  Widget build(BuildContext context) => Positioned(
    right: 14,
    bottom: 10,
    child: Text(
      '© OpenStreetMap contributors',
      style: WarangType.caption.copyWith(
        fontSize: 9,
        color: WarangColors.lightSoft.withValues(alpha: .8),
      ),
    ),
  );
}

void main() {
  testWidgets('AD-001 showcase', (tester) async {
    final problems = phraseProblems(_phrases);
    if (problems.isNotEmpty) fail('Pacing rules broken:\n$problems');

    final world = (await tester.runAsync(AdWorld.create))!;
    final target = world.target;

    tester.view.physicalSize = showcaseStage * showcasePixelRatio;
    tester.view.devicePixelRatio = showcasePixelRatio;
    addTearDown(tester.view.reset);

    final time = ValueNotifier<double>(0);
    final leftShot = ValueNotifier<ui.Image?>(null);
    final rightShot = ValueNotifier<ui.Image?>(null);
    final boundary = GlobalKey();
    final screen = GlobalKey();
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
                  leftShot: leftShot,
                  rightShot: rightShot,
                  app: RepaintBoundary(
                    key: screen,
                    child: Builder(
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
    // Walk the camera along the zoom-out path once before 0:00, so every
    // tile level and photo pin is decoded before its frame is drawn.
    for (var step = 0; step <= 24; step++) {
      final k = step / 24;
      map().moveToCoordinate(
        target.latitude + (_finalCenter.latitude - target.latitude) * k,
        target.longitude + (_finalCenter.longitude - target.longitude) * k,
        15 + (_finalZoom - 15) * k,
      );
      await settle(2);
    }
    map().moveToCoordinate(kalibo.latitude, kalibo.longitude, 15);
    await settle(8);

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

    Future<void> shoot(ValueNotifier<ui.Image?> into) async {
      await tester.runAsync(() async {
        final render =
            screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        into.value = await render.toImage(pixelRatio: 1.6);
      });
    }

    LatLng? zoomFrom;
    final beats = <Beat>[
      // Place search.
      Beat(_T.search, () => pressDown(find.bySemanticsLabel('Find a place'))),
      Beat(_T.search + .1, release),
      for (var i = 1; i <= _query.length; i++)
        Beat(_T.search + .5 + i * .22, () async {
          await tester.enterText(
            find.byType(TextField).last,
            _query.substring(0, i),
          );
        }),
      Beat(_T.search + 1.5, () => wait(300)),
      Beat(_T.capture - 0.5, () async {
        final result = find.textContaining(target.name);
        if (result.evaluate().isNotEmpty) {
          await pressDown(result);
          return;
        }
        // Search ranks by name before distance until the nearest-first
        // fix lands, so the Kalibo cafe may be off the list. The film then
        // closes the sheet and flies to the cafe; it must not ship this way.
        stdout.writeln('AD-001 WARNING: "${target.name}" not in results');
        Navigator.of(find.byType(BottomSheet).evaluate().first).pop();
        map().moveToPlace(LatLng(target.latitude, target.longitude));
      }),
      Beat(_T.capture - .4, release),

      // Capture.
      Beat(_T.capture + .1, () => pressDown(find.byType(WarangCaptureButton))),
      Beat(_T.capture + .2, release),
      Beat(_T.capture + .35, () => wait(400)),
      Beat(_T.capture + 1.0, () => shoot(leftShot)),
      Beat(_T.capture + 1.6, () async {
        final chip = find.textContaining('At ');
        if (chip.evaluate().isNotEmpty) await pressDown(chip);
      }),
      Beat(_T.capture + 1.7, release),
      Beat(_T.save, () => pressDown(find.text('Save'))),
      Beat(_T.save + .1, release),
      Beat(_T.save + .2, () => wait(600)),

      // The You sheet, then the new stamp.
      Beat(_T.you, () => pressDown(find.byTooltip('You'))),
      Beat(_T.you + .1, release),
      Beat(
        _T.stamp,
        () => pressDown(find.bySemanticsLabel(RegExp('^Kape lover'))),
      ),
      Beat(_T.stamp + .1, release),
      Beat(_T.stamp + 2.2, () => shoot(rightShot)),

      // Back to the map, which zooms out over the islands.
      Beat(_T.trio - .3, () async {
        Navigator.of(
          find.byType(BottomSheet).evaluate().first,
        ).popUntil((route) => route.isFirst);
      }),
      Beat(_T.zoom, () async {
        final center = map().center;
        zoomFrom = LatLng(center.latitude, center.longitude);
      }),
    ];

    final sink = await tester.runAsync(
      () => FrameSink.open(
        'build/ad/showcase',
        _fps,
        probe: _mode == 'probe',
        fileName: 'ad-001-showcase.mp4',
      ),
    );
    final frames = ((_until ?? _T.end) * _fps).round();
    for (var frame = 0; frame < frames; frame++) {
      final t = frame / _fps;
      time.value = t;
      for (final beat in beats) {
        if (!beat.done && t >= beat.time) {
          beat.done = true;
          await beat.run();
        }
      }
      final from = zoomFrom;
      if (from != null && t >= _T.zoom) {
        // The app has no token for a 3 s camera move, so it eases in and
        // out: a calm start reads better and lets each tile level load.
        final k = Curves.easeInOutCubic.transform(
          ((t - _T.zoom) / _T.zoomSeconds).clamp(0.0, 1.0),
        );
        map().moveToCoordinate(
          from.latitude + (_finalCenter.latitude - from.latitude) * k,
          from.longitude + (_finalCenter.longitude - from.longitude) * k,
          15 + (_finalZoom - 15) * k,
        );
      }
      await tester.pump(Duration(microseconds: (1e6 / _fps).round()));
      await tester.runAsync(() async {
        // The zoom out needs longer real-time turns so each new tile level
        // decodes before its frame is drawn.
        final zooming = from != null && t < _T.zoom + _T.zoomSeconds + .5;
        await Future<void>.delayed(Duration(milliseconds: zooming ? 200 : 4));
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: showcasePixelRatio);
        await sink!.add(image, frame, _fps);
        image.dispose();
      });
    }
    stdout.writeln('AD-001 showcase: $frames frames');
    await tester.runAsync(() => sink!.close());
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await tester.runAsync(world.close);
  });
}
