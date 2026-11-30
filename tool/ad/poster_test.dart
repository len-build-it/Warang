// AD-002: a portrait poster for Warang, made from the real app.
//
// The test drives the app through a cafe visit, photographs three of its
// screens (capture, the zoomed-out map, and the Kape lover stamp), then lays
// them out in flat phones with Gala, the wordmark, and the copy, all in the
// app's own fonts, colours, and clay. Run manually:
//
//   flutter test tool/ad/poster_test.dart
//
// Output: build/ad/poster/warang-poster.png at A-series 1:1.414, 2480x3508
// (A4 at 300 dpi).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:warang/app/app.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/features/map/warang_map.dart';

import 'ad_kit.dart';
import 'showcase.dart';

/// The poster in logical pixels, and the scale to A4 at 300 dpi.
const _poster = Size(540, 763.7);
const _pixelRatio = 2480 / 540;

/// The map shot: Panay and its neighbours, with every pin.
const _mapCenter = LatLng(11.15, 122.55);
const _mapZoom = 7.6;

// ------------------------------------------------------------ the poster

class _Poster extends StatelessWidget {
  const _Poster({
    required this.capture,
    required this.map,
    required this.stamp,
  });

  final ui.Image capture;
  final ui.Image map;
  final ui.Image stamp;

  @override
  Widget build(BuildContext context) {
    final look = StageLook.day(WarangKeepsake.amber);
    Widget screen(ui.Image image) => RawImage(image: image, fit: BoxFit.cover);
    const left = PhonePose(center: Offset(-152, 84), scale: .5);
    const right = PhonePose(center: Offset(152, 84), scale: .5);
    const middle = PhonePose(center: Offset(0, 62), scale: .6);
    return Stack(
      fit: StackFit.expand,
      children: [
        StageBackdrop(t: 0, first: look, cuts: const []),
        // Clay confetti caught mid-air behind the phones.
        const BurstView(
          burst: Burst(0, Offset(0, -40), count: 44, seed: 5),
          t: .42,
        ),
        PhoneShadow(pose: left, look: look),
        ShowcasePhone(pose: left, app: screen(capture)),
        PhoneShadow(pose: right, look: look),
        ShowcasePhone(pose: right, app: screen(stamp)),
        PhoneShadow(pose: middle, look: look),
        ShowcasePhone(pose: middle, app: screen(map)),
        // Gala and the wordmark.
        Positioned(
          top: 34,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClaySurface(
                depth: ClayDepth.clay3,
                tone: WarangKeepsake.amber,
                circle: true,
                child: SizedBox.square(
                  dimension: 92,
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: Image.asset('assets/maya/body.png'),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Text(
                'Warang',
                style: WarangType.wordmark.copyWith(
                  fontSize: 68,
                  color: WarangColors.lightInk,
                ),
              ),
            ],
          ),
        ),
        PhraseView(
          phrase: const Phrase(
            'Mapa ng lakad mo.',
            0,
            99,
            top: 146,
            highlight: {0},
          ),
          t: 9,
          look: look,
        ),
        // The promise, under the phones.
        Positioned(
          left: 24,
          right: 24,
          bottom: 30,
          child: Column(
            children: [
              const Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Fact('Isang tap', WarangKeepsake.amber),
                  _Fact('Offline', WarangKeepsake.dagat),
                  _Fact('Walang account', WarangKeepsake.kalamansi),
                  _Fact('Sa phone mo lang', WarangKeepsake.santan),
                ],
              ),
              const SizedBox(height: 14),
              Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Tara, '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: ClaySurface(
                        depth: ClayDepth.clay2,
                        tone: WarangKeepsake.amber,
                        borderRadius: BorderRadius.circular(
                          WarangRadius.control,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                          child: Text(
                            'gala!',
                            style: WarangType.displayL.copyWith(
                              color: WarangColors.accentInk,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                style: WarangType.displayL.copyWith(
                  color: WarangColors.lightInk,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          right: 10,
          bottom: 8,
          child: Text(
            '© OpenStreetMap contributors',
            style: WarangType.caption.copyWith(
              fontSize: 6,
              color: WarangColors.lightSoft.withValues(alpha: .8),
            ),
          ),
        ),
      ],
    );
  }
}

/// One promise of the app, on a small tinted clay chip.
class _Fact extends StatelessWidget {
  const _Fact(this.text, this.tone);
  final String text;
  final KeepsakeTone tone;

  @override
  Widget build(BuildContext context) => ClaySurface(
    depth: ClayDepth.clay1,
    color: tone.lightTint,
    borderRadius: BorderRadius.circular(WarangRadius.pill),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Text(
        text,
        style: WarangType.button.copyWith(fontSize: 14, color: tone.lightText),
      ),
    ),
  );
}

void main() {
  testWidgets('AD-002 poster', (tester) async {
    final world = (await tester.runAsync(AdWorld.create))!;
    final target = world.target;

    tester.view.physicalSize = _poster * _pixelRatio;
    tester.view.devicePixelRatio = _pixelRatio;
    addTearDown(tester.view.reset);

    final poster = ValueNotifier<Widget?>(null);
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
                child: ValueListenableBuilder<Widget?>(
                  valueListenable: poster,
                  builder: (context, done, _) =>
                      done ??
                      // While shooting, the app runs at phone size.
                      Center(
                        child: RepaintBoundary(
                          key: screen,
                          child: SizedBox.fromSize(
                            size: phoneScreen,
                            child: MediaQuery(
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

    Future<void> tap(Finder finder) async {
      await tester.tap(finder.first, warnIfMissed: false);
      await settle(10);
    }

    Future<ui.Image> shoot() async => (await tester.runAsync(() {
      final render =
          screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      // Sharp at print size: the side phones are about 1.6 phone pixels
      // per poster pixel.
      return render.toImage(pixelRatio: 3);
    }))!;

    WarangMapSurfaceState map() =>
        tester.state<WarangMapSurfaceState>(find.byType(WarangMapSurface));

    await settle(20);
    map().moveToCoordinate(target.latitude, target.longitude, 15.5);
    await settle(20);

    // Capture at the cafe.
    await tap(find.byType(WarangCaptureButton));
    await settle(10);
    final chip = find.textContaining('At ');
    if (chip.evaluate().isNotEmpty) await tap(chip);
    final capture = await shoot();
    await tap(find.text('Save'));
    await settle(20);

    // The new stamp.
    await tap(find.byTooltip('You'));
    await tap(find.bySemanticsLabel(RegExp('^Kape lover')));
    await settle(10);
    final stamp = await shoot();

    // Every pin, from above the islands.
    Navigator.of(
      find.byType(BottomSheet).evaluate().first,
    ).popUntil((route) => route.isFirst);
    await settle(10);
    for (var step = 1; step <= 16; step++) {
      final k = step / 16;
      map().moveToCoordinate(
        target.latitude + (_mapCenter.latitude - target.latitude) * k,
        target.longitude + (_mapCenter.longitude - target.longitude) * k,
        15.5 + (_mapZoom - 15.5) * k,
      );
      await settle(3);
    }
    await settle(30);
    final mapShot = await shoot();

    poster.value = _Poster(capture: capture, map: mapShot, stamp: stamp);
    await settle(10);
    await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: _pixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final out = File(p.join('build', 'ad', 'poster', 'warang-poster.png'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
      stdout.writeln('AD-002: ${out.path} ${image.width}x${image.height}');
    });

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await tester.runAsync(world.close);
  });
}
