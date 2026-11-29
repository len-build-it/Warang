// Renders the AD-001 promo video by driving the real Warang app.
//
// The app's own widgets, fonts, clay, and springs draw every frame; the
// harness only taps, types, moves the camera, and draws the captions, the
// hook, and the end card with the app's components. Run manually:
//
//   flutter test tool/ad/ad_render_test.dart \
//     --dart-define=AD_MODE=probe     # key frames as PNG every 0.5 s
//   flutter test tool/ad/ad_render_test.dart \
//     --dart-define=AD_MODE=render    # every frame to ffmpeg, 1080x1920
//
// Output: build/ad/. Inputs: tool/ad/ad_001_cues.json (voice timing),
// build/ad/tiles/{z}_{x}_{y}.png (OpenStreetMap tiles, optional), and
// build/ad/photos/*.jpg (optional; generated stand-ins otherwise).
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warang/app/app.dart';
import 'package:warang/app/app_state.dart';
import 'package:warang/app/device_providers.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/places/place_book.dart';
import 'package:warang/data/places/place_book_installer.dart';
import 'package:warang/data/repository.dart';
import 'package:warang/features/map/map_tile_store.dart';
import 'package:warang/features/map/warang_map.dart';

const _mode = String.fromEnvironment('AD_MODE', defaultValue: 'probe');

/// Stops a probe early, in seconds, for quick looks at one scene.
final _until = double.tryParse(const String.fromEnvironment('AD_UNTIL'));

/// The stage: the app's 390 wide phone, cut to 9:16, drawn at 1080x1920.
const _stage = Size(390, 693.333);
const _pixelRatio = 1080 / 390;

// Kalibo, Aklan: where the search, capture, and stamp scenes happen.
const _kalibo = LatLng(11.7065, 122.3680);

/// The cafe the new visit happens at, and the two visited before it.
const _targetCafe = 'Pedres Café';
const _earlierCafes = ['Tierra Vega Café', 'Bean and Hops Coffee'];

/// Where the zoom out comes to rest: Panay and its neighbours.
const _finalCenter = LatLng(11.0, 122.85);
const _finalZoom = 6.9;

/// What the person types into place search, one letter at a time.
const _query = 'cafe';

class _ReadyPlaceBookNotifier extends PlaceBookNotifier {
  _ReadyPlaceBookNotifier(this._book);
  final PlaceBook _book;

  @override
  PlaceBookState build() => PlaceBookState.ready(_book);
}

// ------------------------------------------------------------ cue sheet

class VoiceCue {
  VoiceCue(this.id, this.start, this.duration, this.text, {this.top = false});
  final String id;
  final double start;
  final double duration;
  final String text;

  /// Caption under the top 14% safe line instead of on the 35% line.
  final bool top;
  double get end => start + duration;
}

class CueSheet {
  CueSheet(this.fps, this.voice, this.end);

  factory CueSheet.load(String path) {
    final json = jsonDecode(File(path).readAsStringSync()) as Map;
    return CueSheet(json['fps'] as int, [
      for (final item in (json['voice'] as List).cast<Map>())
        VoiceCue(
          item['id'] as String,
          (item['start'] as num).toDouble(),
          (item['duration'] as num).toDouble(),
          item['text'] as String,
          top: item['caption'] == 'top',
        ),
    ], (json['end'] as num).toDouble());
  }

  final int fps;
  final List<VoiceCue> voice;
  final double end;

  VoiceCue cue(String id) => voice.firstWhere((cue) => cue.id == id);
}

// ------------------------------------------------------------ pacing rules

/// How long a caption stays after its voice line ends.
const captionLinger = 0.6;

/// AD-001 pacing rules, checked before any frame is drawn.
List<String> pacingProblems(CueSheet sheet, List<TextCue> labels) {
  final problems = <String>[];
  for (var i = 0; i < sheet.voice.length; i++) {
    final cue = sheet.voice[i];
    final words = cue.text.split(RegExp(r'\s+')).length;
    final shown = cue.duration + captionLinger;
    if (shown < 0.3 * words + 0.6) {
      problems.add(
        '${cue.id}: caption shows ${shown.toStringAsFixed(1)} s '
        'for $words words',
      );
    }
    if (i + 1 < sheet.voice.length) {
      final gap = sheet.voice[i + 1].start - cue.end;
      if (gap < 0.6) {
        problems.add(
          '${cue.id}: only ${gap.toStringAsFixed(2)} s before '
          '${sheet.voice[i + 1].id}',
        );
      }
    }
  }
  for (final label in labels) {
    final words = label.text.split(RegExp(r'\s+')).length;
    if (words > 3) problems.add('label "${label.text}" has $words words');
    if (label.end - label.start < 1.0 + 0.3 * words) {
      problems.add('label "${label.text}" is too short to read');
    }
    for (final cue in sheet.voice) {
      final captionEnd = cue.end + captionLinger;
      if (label.start < captionEnd && cue.start < label.end) {
        problems.add('label "${label.text}" overlaps caption ${cue.id}');
      }
    }
  }
  return problems;
}

class TextCue {
  const TextCue(this.text, this.start, this.end);
  final String text;
  final double start;
  final double end;
}

// ------------------------------------------------------------ overlay

/// What the harness draws over the app at time [t].
class AdOverlay extends StatelessWidget {
  const AdOverlay({
    super.key,
    required this.time,
    required this.sheet,
    required this.labels,
    required this.hookPhotos,
    required this.hookEnd,
    required this.endCardStart,
  });

  final ValueListenable<double> time;
  final CueSheet sheet;
  final List<TextCue> labels;
  final List<ImageProvider> hookPhotos;
  final double hookEnd;
  final double endCardStart;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: time,
    builder: (context, t, _) => Stack(
      fit: StackFit.expand,
      children: [
        if (t < hookEnd + WarangMotion.fade.inMilliseconds / 1000)
          Opacity(
            opacity: _fadeOut(t, hookEnd),
            child: _HookPile(t: t, photos: hookPhotos),
          ),
        if (t >= endCardStart)
          Opacity(
            opacity: _fadeIn(t, endCardStart),
            child: _EndCard(t: t - endCardStart),
          ),
        for (final label in labels)
          if (t >= label.start && t < label.end + .15) _Label(cue: label, t: t),
        for (final cue in sheet.voice)
          if (t >= cue.start && t < cue.end + captionLinger + .15)
            _Caption(cue: cue, t: t),
        if (t >= hookEnd && t < endCardStart) const _OsmCredit(),
      ],
    ),
  );
}

double get _fadeSeconds => WarangMotion.fade.inMilliseconds / 1000;

double _fadeIn(double t, double start) =>
    ((t - start) / _fadeSeconds).clamp(0.0, 1.0);

double _fadeOut(double t, double end) =>
    (1 - (t - end) / _fadeSeconds).clamp(0.0, 1.0);

/// The app's `pop` spring as a value at [seconds] after it starts.
double _pop(double seconds) {
  if (seconds <= 0) return 0;
  return WarangMotion.pop.simulate(0, 1).x(seconds);
}

/// Narration caption: one full line in a clay pill, Atkinson bold 19, from
/// the start of the voice line until [captionLinger] after it ends.
class _Caption extends StatelessWidget {
  const _Caption({required this.cue, required this.t});
  final VoiceCue cue;
  final double t;

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    final opacity = math.min(
      _fadeIn(t, cue.start),
      _fadeOut(t, cue.end + captionLinger),
    );
    return Positioned(
      left: 24,
      right: 24,
      // The pill sits just under the top 14% safe line, or with its bottom
      // on the 35% safe line.
      top: cue.top ? _stage.height * .14 + 12 : null,
      bottom: cue.top ? null : _stage.height * .35,
      child: Opacity(
        opacity: opacity,
        child: Center(
          child: ClaySurface(
            depth: ClayDepth.clay2,
            borderRadius: BorderRadius.circular(WarangRadius.control),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Text(
                cue.text,
                textAlign: TextAlign.center,
                style: WarangType.titleS.copyWith(color: neutrals.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A short scene label: an amber clay chip, at most three words.
class _Label extends StatelessWidget {
  const _Label({required this.cue, required this.t});
  final TextCue cue;
  final double t;

  @override
  Widget build(BuildContext context) {
    final scale = .9 + .1 * _pop(t - cue.start);
    return Positioned(
      left: 0,
      right: 0,
      bottom: _stage.height * .35,
      child: Opacity(
        opacity: math.min(_fadeIn(t, cue.start), _fadeOut(t, cue.end)),
        child: Center(
          child: Transform.scale(
            scale: scale,
            child: ClaySurface(
              depth: ClayDepth.clay2,
              tone: WarangKeepsake.amber,
              borderRadius: BorderRadius.circular(WarangRadius.pill),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Text(
                  cue.text,
                  style: WarangType.button.copyWith(
                    color: WarangColors.accentInk,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// OpenStreetMap's credit, required wherever the map shows.
class _OsmCredit extends StatelessWidget {
  const _OsmCredit();

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    return Positioned(
      right: 10,
      top: 8,
      child: Text(
        '© OpenStreetMap contributors',
        style: WarangType.caption.copyWith(
          fontSize: 9,
          color: neutrals.inkSoft.withValues(alpha: .8),
        ),
      ),
    );
  }
}

/// S1: the problem. A camera roll of look-alike photos drifting up slowly,
/// flat, on the app's ground colour.
class _HookPile extends StatelessWidget {
  const _HookPile({required this.t, required this.photos});
  final double t;
  final List<ImageProvider> photos;

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    // Drifts 60 logical px over the scene, slowing to a stop.
    final drift = 60 * Curves.easeOut.transform((t / 4.6).clamp(0.0, 1.0));
    const columns = 3;
    const gap = 3.0;
    final cell = (_stage.width - gap * (columns - 1)) / columns;
    return ColoredBox(
      color: neutrals.ground,
      child: ClipRect(
        child: Transform.translate(
          offset: Offset(0, -drift),
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (var i = 0; i < 24; i++)
                SizedBox(
                  width: cell,
                  height: cell,
                  child: Image(
                    image: photos[i % photos.length],
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// S6: the end card. Ground colour, Gala, the wordmark, and the promise.
class _EndCard extends StatelessWidget {
  const _EndCard({required this.t});

  /// Seconds since the end card started.
  final double t;

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    final gala = _pop(t - .15);
    final word = _pop(t - .45);
    return ColoredBox(
      color: neutrals.ground,
      child: Padding(
        padding: EdgeInsets.only(top: _stage.height * .14),
        child: Column(
          children: [
            Transform.scale(
              scale: .6 + .4 * gala,
              child: Opacity(
                opacity: gala.clamp(0.0, 1.0),
                child: ClaySurface(
                  depth: ClayDepth.clay3,
                  tone: WarangKeepsake.amber,
                  borderRadius: BorderRadius.circular(WarangRadius.pill),
                  child: SizedBox(
                    width: 168,
                    height: 168,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Image.asset('assets/maya/body.png'),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Transform.scale(
              scale: .8 + .2 * word,
              child: Opacity(
                opacity: word.clamp(0.0, 1.0),
                child: Text(
                  'Warang',
                  style: WarangType.wordmark.copyWith(color: neutrals.ink),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ recording

/// Streams frames to ffmpeg, or writes a PNG every half second in probe
/// mode.
class FrameSink {
  FrameSink._(this._ffmpeg, this._probeDir);

  static Future<FrameSink> open(String outDir, int fps) async {
    Directory(outDir).createSync(recursive: true);
    if (_mode == 'probe') {
      final dir = Directory(p.join(outDir, 'probe'))
        ..createSync(recursive: true);
      for (final file in dir.listSync()) {
        file.deleteSync();
      }
      return FrameSink._(null, dir.path);
    }
    final ffmpeg = await Process.start('ffmpeg', [
      '-y',
      '-loglevel',
      'error',
      '-f',
      'rawvideo',
      '-pix_fmt',
      'rgba',
      '-s',
      '1080x1920',
      '-r',
      '$fps',
      '-i',
      '-',
      '-c:v',
      'libx264',
      '-preset',
      'slow',
      '-crf',
      '16',
      '-pix_fmt',
      'yuv420p',
      '-movflags',
      '+faststart',
      p.join(outDir, 'ad-001-video.mp4'),
    ]);
    ffmpeg.stderr.listen(stderr.add);
    return FrameSink._(ffmpeg, null);
  }

  final Process? _ffmpeg;
  final String? _probeDir;

  Future<void> add(ui.Image image, int frame, int fps) async {
    if (_probeDir != null) {
      if (frame % (fps ~/ 2) != 0) return;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final seconds = (frame / fps).toStringAsFixed(1).padLeft(4, '0');
      File(
        p.join(_probeDir, 't$seconds.png'),
      ).writeAsBytesSync(png!.buffer.asUint8List());
      return;
    }
    final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    _ffmpeg!.stdin.add(raw!.buffer.asUint8List());
    await _ffmpeg.stdin.flush();
  }

  Future<void> close() async {
    final ffmpeg = _ffmpeg;
    if (ffmpeg == null) return;
    await ffmpeg.stdin.close();
    final code = await ffmpeg.exitCode;
    if (code != 0) throw StateError('ffmpeg exited with $code');
  }
}

/// One scripted step, run on the frame at [time].
class Beat {
  Beat(this.time, this.run);
  final double time;
  final Future<void> Function() run;
  bool done = false;
}

// ------------------------------------------------------------ fixtures

Future<void> _loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final file in files) {
    final bytes = File(file).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

/// A stand-in photo when no real one is supplied: a soft two-tone gradient.
Uint8List _standInPhoto(int seed) {
  final palettes = [
    [img.ColorRgb8(120, 80, 50), img.ColorRgb8(230, 200, 160)],
    [img.ColorRgb8(40, 120, 180), img.ColorRgb8(240, 210, 150)],
    [img.ColorRgb8(200, 90, 60), img.ColorRgb8(250, 210, 150)],
    [img.ColorRgb8(30, 140, 90), img.ColorRgb8(200, 230, 160)],
    [img.ColorRgb8(90, 60, 140), img.ColorRgb8(240, 150, 120)],
    [img.ColorRgb8(160, 110, 70), img.ColorRgb8(245, 225, 190)],
  ];
  final colors = palettes[seed % palettes.length];
  final image = img.Image(width: 600, height: 800);
  for (var y = 0; y < image.height; y++) {
    final t = y / image.height;
    final color = img.ColorRgb8(
      (colors[0].r * (1 - t) + colors[1].r * t).round(),
      (colors[0].g * (1 - t) + colors[1].g * t).round(),
      (colors[0].b * (1 - t) + colors[1].b * t).round(),
    );
    for (var x = 0; x < image.width; x++) {
      image.setPixel(x, y, color);
    }
  }
  return img.encodeJpg(image, quality: 90);
}

/// Real photos from build/ad/photos/ in name order, else stand-ins.
List<Uint8List> _photos(int count) {
  final dir = Directory('build/ad/photos');
  final files = dir.existsSync()
      ? (dir
            .listSync()
            .whereType<File>()
            .where(
              (file) => RegExp(
                r'\.(jpe?g|png)$',
                caseSensitive: false,
              ).hasMatch(file.path),
            )
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      : <File>[];
  return [
    for (var i = 0; i < count; i++)
      files.isEmpty
          ? _standInPhoto(i)
          : files[i % files.length].readAsBytesSync(),
  ];
}

/// Copies tiles from build/ad/tiles/ into the app's tile cache, so the map
/// draws real OpenStreetMap ground with no network.
Future<int> _seedTiles(MapTileStore store) async {
  final dir = Directory('build/ad/tiles');
  if (!dir.existsSync()) return 0;
  var count = 0;
  for (final file in dir.listSync().whereType<File>()) {
    final match = RegExp(
      r'(\d+)_(\d+)_(\d+)\.png$',
    ).firstMatch(p.basename(file.path));
    if (match == null) continue;
    await store.put(
      MapTileRecord(
        z: int.parse(match[1]!),
        x: int.parse(match[2]!),
        y: int.parse(match[3]!),
        layerId: 'osm-standard',
        bytes: file.readAsBytesSync(),
        fetchedAt: DateTime.now(),
      ),
    );
    count++;
  }
  return count;
}

// ------------------------------------------------------------ the film

void main() {
  testWidgets('AD-001 promo', (tester) async {
    final sheet = CueSheet.load('tool/ad/ad_001_cues.json');
    final fps = sheet.fps;
    final frameSeconds = 1 / fps;

    // Scene boundaries follow the voice: each scene ends a breath after its
    // last line, so a recorded line that runs long moves the scenes with it.
    final hookEnd = sheet.cue('VO02').start - 1.4;
    final searchStart = hookEnd;
    final captureStart = sheet.cue('VO03').start - .6;
    final stampStart = sheet.cue('VO05').start - .8;
    final zoomStart = sheet.cue('VO06').start - .4;
    final endCardStart = sheet.cue('VO07').start - .6;

    final labels = <TextCue>[
      // Shown while the results list is up and no caption is on screen.
      TextCue(
        'Tara, gala!',
        sheet.cue('VO07').end + captionLinger + .2,
        sheet.end,
      ),
      TextCue(
        'Offline search',
        sheet.cue('VO02').end + captionLinger + .2,
        captureStart - .2,
      ),
    ];
    final problems = pacingProblems(sheet, labels);
    if (problems.isNotEmpty) {
      fail('Pacing rules broken:\n${problems.join('\n')}');
    }

    // ---------------------------------------------------------- set up
    late Directory documents;
    late WarangDatabase database;
    late WarangRepository repository;
    late PhotoStore photoStore;
    late MapTileStore tileStore;
    late PlaceBook placeBook;
    late File capturedPhoto;
    late List<ImageProvider> hookPhotos;
    late BookPlace target;

    await tester.runAsync(() async {
      sqfliteFfiInit();
      sqflite.databaseFactory = databaseFactoryFfi;
      final fonts = p.join(Directory.current.path, 'assets', 'fonts');
      await _loadFont('Bagel Fat One', [
        p.join(fonts, 'BagelFatOne-Regular.ttf'),
      ]);
      await _loadFont('Atkinson Hyperlegible Next', [
        p.join(fonts, 'AtkinsonHyperlegibleNext-Regular.ttf'),
        p.join(fonts, 'AtkinsonHyperlegibleNext-SemiBold.ttf'),
        p.join(fonts, 'AtkinsonHyperlegibleNext-Bold.ttf'),
      ]);
      await _loadFont('Shantell Sans', [
        p.join(fonts, 'ShantellSans-Medium.ttf'),
      ]);
      await _loadFont('WarangIcons', [p.join(fonts, 'WarangIcons.ttf')]);

      documents = Directory.systemTemp.createTempSync('warang_ad_');
      database = WarangDatabase.memory();
      photoStore = PhotoStore(documentsDirectory: documents);
      repository = WarangRepository(database, photoStore: photoStore);
      await repository.initialize();
      tileStore = MapTileStore(databasePath: sqflite.inMemoryDatabasePath);
      final tiles = await _seedTiles(tileStore);
      stdout.writeln('AD-001: $tiles map tiles seeded');
      // A copy, so opening the book never touches the bundled asset.
      placeBook = PlaceBook.openFile(
        File(
          'assets/place_book/place_book.sqlite',
        ).copySync(p.join(documents.path, 'place_book.sqlite')),
      );

      // ------------------------------------------------ the person's map
      await repository.setName('Len');
      final photos = _photos(16);
      hookPhotos = [for (final bytes in photos) MemoryImage(bytes)];

      // Real Kalibo cafes from the bundled place book: two earlier visits on
      // two days, so the third visit, at [_targetCafe], reaches the first
      // Cafe stamp, "Kape lover".
      Future<BookPlace> cafe(String name) async => (await placeBook.search(
        name,
      )).firstWhere((place) => place.name == name && place.town == 'Kalibo');
      final earlier = [for (final name in _earlierCafes) await cafe(name)];
      target = await cafe(_targetCafe);
      var index = 0;
      Future<void> addMoment(
        double lat,
        double lon,
        DateTime at, {
        String? caption,
        BookPlace? place,
      }) async {
        final stored = await photoStore.storeBytesAsset(photos[index++ % 16]);
        await repository.addMoment(
          caption: caption,
          latitude: lat,
          longitude: lon,
          place: place,
          relPath: stored.relPath,
          thumbRelPath: stored.thumbRelPath,
          width: stored.width,
          height: stored.height,
          bytes: stored.bytes,
          capturedAt: at,
        );
      }

      for (var i = 0; i < earlier.length; i++) {
        await addMoment(
          earlier[i].latitude,
          earlier[i].longitude,
          DateTime(2026, 10, 4 + i * 9, 15, 20),
          place: earlier[i],
        );
      }
      // Pins across the islands for the zoom out.
      const elsewhere = [
        (11.9686, 121.9180), // Boracay, White Beach
        (11.9450, 121.9390), // Boracay, Bulabog
        (10.6969, 122.5644), // Iloilo City
        (10.5833, 122.6333), // Guimaras
        (11.5853, 122.7511), // Roxas City
        (10.7440, 121.9410), // San Jose de Buenavista
        (10.3157, 123.8854), // Cebu City
        (11.9300, 121.9500), // Caticlan
        (11.8085, 122.0890), // Nabas
      ];
      for (var i = 0; i < elsewhere.length; i++) {
        await addMoment(
          elsewhere[i].$1,
          elsewhere[i].$2,
          DateTime(2026, 3 + i % 8, 3 + i, 11),
        );
      }
      await tileStore.saveCamera(_kalibo, 15);

      capturedPhoto = File(p.join(documents.path, 'kape.jpg'))
        ..writeAsBytesSync(photos[2]);
      for (final image in hookPhotos.take(6)) {
        final completer = image.resolve(ImageConfiguration.empty);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        completer.removeListener(ImageStreamListener((_, _) {}));
      }
    });

    // ---------------------------------------------------------- stage
    tester.view.physicalSize = Size(
      _stage.width * _pixelRatio,
      _stage.height * _pixelRatio,
    );
    tester.view.devicePixelRatio = _pixelRatio;
    tester.view.padding = const FakeViewPadding(top: 40, bottom: 40);
    tester.view.viewPadding = const FakeViewPadding(top: 40, bottom: 40);
    addTearDown(tester.view.reset);

    final time = ValueNotifier<double>(0);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repository),
          mapTileStoreProvider.overrideWithValue(tileStore),
          placeBookProvider.overrideWith(
            () => _ReadyPlaceBookNotifier(placeBook),
          ),
          locationReaderProvider.overrideWithValue(
            () async => LocationFix(
              latitude: target.latitude,
              longitude: target.longitude,
            ),
          ),
          cameraPickerProvider.overrideWithValue(
            () async => XFile(capturedPhoto.path),
          ),
        ],
        child: RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildWarangTheme(Brightness.light),
            themeMode: ThemeMode.light,
            builder: (context, child) => Stack(
              fit: StackFit.expand,
              children: [
                child!,
                IgnorePointer(
                  child: Material(
                    type: MaterialType.transparency,
                    child: AdOverlay(
                      time: time,
                      sheet: sheet,
                      labels: labels,
                      hookPhotos: hookPhotos,
                      hookEnd: hookEnd,
                      endCardStart: endCardStart,
                    ),
                  ),
                ),
              ],
            ),
            home: const WarangHome(),
          ),
        ),
      ),
    );

    // Let the database, tiles, and photos load before 0:00.
    Future<void> settle([int rounds = 12]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle(30);

    // Walk the camera along the zoom-out path once before 0:00, so every
    // tile level and photo pin is decoded before its frame is drawn.
    {
      final state = tester.state<WarangMapSurfaceState>(
        find.byType(WarangMapSurface),
      );
      for (var step = 0; step <= 24; step++) {
        final k = step / 24;
        state.moveToCoordinate(
          target.latitude + (_finalCenter.latitude - target.latitude) * k,
          target.longitude + (_finalCenter.longitude - target.longitude) * k,
          15 + (_finalZoom - 15) * k,
        );
        await settle(2);
      }
      state.moveToCoordinate(_kalibo.latitude, _kalibo.longitude, 15);
      await settle(6);
    }

    // ---------------------------------------------------------- script
    TestGesture? held;
    Future<void> pressDown(Finder finder) async {
      held = await tester.startGesture(tester.getCenter(finder.first));
    }

    Future<void> release() async {
      await held?.up();
      held = null;
    }

    WarangMapSurfaceState map() =>
        tester.state<WarangMapSurfaceState>(find.byType(WarangMapSurface));

    // A slow camera move over [seconds], eased like the app's sheet spring
    // but with no bounce, so it reads as one calm move.
    const cameraMove = WarangSpring(Duration(milliseconds: 3600), 0);
    LatLng? moveFrom;
    double? zoomFrom;

    final beats = <Beat>[
      // S2 Place search.
      Beat(
        searchStart + .3,
        () => pressDown(find.bySemanticsLabel('Find a place')),
      ),
      Beat(searchStart + .4, release),
      for (var i = 1; i <= _query.length; i++)
        Beat(searchStart + .8 + i * .22, () async {
          await tester.enterText(
            find.byType(TextField).last,
            _query.substring(0, i),
          );
        }),
      Beat(sheet.cue('VO02').end + .8, () async {
        // Search runs on the place book in real time.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
      }),
      Beat(captureStart - 1.6, () async {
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
      Beat(captureStart - 1.5, release),

      // S3 Capture.
      Beat(captureStart + .2, () async {
        await pressDown(find.byType(WarangCaptureButton));
      }),
      Beat(captureStart + .3, release),
      Beat(captureStart + .6, () async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 400)),
        );
      }),
      Beat(sheet.cue('VO03').end + .3, () async {
        final chip = find.textContaining('At ');
        if (chip.evaluate().isNotEmpty) await pressDown(chip);
      }),
      Beat(sheet.cue('VO03').end + .4, release),
      Beat(sheet.cue('VO04').start - 1.0, () => pressDown(find.text('Save'))),
      Beat(sheet.cue('VO04').start - .9, release),
      Beat(sheet.cue('VO04').start - .8, () async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 600)),
        );
      }),

      // S4 Stamp: the You sheet with the new Cafe stamp.
      Beat(stampStart, () => pressDown(find.byTooltip('You'))),
      Beat(stampStart + .1, release),
      // Open the new stamp's page once the sheet has settled.
      Beat(
        stampStart + 1.4,
        () => pressDown(find.bySemanticsLabel(RegExp('^Kape lover'))),
      ),
      Beat(stampStart + 1.5, release),

      // S5 Zoom out.
      // Both sheets slide away together, back to the map.
      Beat(zoomStart - .6, () async {
        Navigator.of(
          find.byType(BottomSheet).evaluate().first,
        ).popUntil((route) => route.isFirst);
      }),
      Beat(zoomStart, () async {
        final camera = map();
        final center = camera.center;
        moveFrom = LatLng(center.latitude, center.longitude);
        zoomFrom = 15;
      }),
    ];

    // ---------------------------------------------------------- record
    final sink = await tester.runAsync(() => FrameSink.open('build/ad', fps));
    final frames = ((_until ?? sheet.end) * fps).round();
    for (var frame = 0; frame < frames; frame++) {
      final t = frame * frameSeconds;
      time.value = t;
      for (final beat in beats) {
        if (!beat.done && t >= beat.time) {
          beat.done = true;
          await beat.run();
        }
      }
      if (moveFrom != null && t >= zoomStart) {
        // A no-bounce spring is still short of its target when its
        // duration ends, so scale it to land exactly at 1.
        final spring = cameraMove.simulate(0, 1);
        final progress =
            (spring.x(math.min(t - zoomStart, 3.6)) / spring.x(3.6)).clamp(
              0.0,
              1.0,
            );
        const to = _finalCenter;
        map().moveToCoordinate(
          moveFrom!.latitude + (to.latitude - moveFrom!.latitude) * progress,
          moveFrom!.longitude + (to.longitude - moveFrom!.longitude) * progress,
          zoomFrom! + (_finalZoom - zoomFrom!) * progress,
        );
      }
      await tester.pump(Duration(microseconds: (frameSeconds * 1e6).round()));
      await tester.runAsync(() async {
        // A real-time turn lets tiles, the database, and photos progress
        // without moving the film's clock.
        // The zoom out needs longer turns so each new tile level decodes
        // before its frame is drawn.
        final zooming = moveFrom != null && t < zoomStart + 4;
        await Future<void>.delayed(Duration(milliseconds: zooming ? 150 : 4));
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: _pixelRatio);
        await sink!.add(image, frame, fps);
        image.dispose();
      });
    }
    stdout.writeln('AD-001: final camera zoom ${map().center}');
    await tester.runAsync(() => sink!.close());
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));

    await tester.runAsync(() async {
      await placeBook.close();
      await tileStore.close();
      repository.dispose();
      await database.close();
    });
  });
}
