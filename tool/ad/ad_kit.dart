// Shared pieces of the Warang ad renders: the cue sheet and its pacing
// rules, the frame sink, and the fixture world the real app runs on.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warang/app/app.dart';
import 'package:warang/app/app_state.dart';
import 'package:warang/app/device_providers.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/places/place_book.dart';
import 'package:warang/data/places/place_book_installer.dart';
import 'package:warang/data/repository.dart';
import 'package:warang/features/map/map_tile_store.dart';

// Kalibo, Aklan: where the search, capture, and stamp scenes happen.
const kalibo = LatLng(11.7065, 122.3680);

/// The cafe the new visit happens at, and the two visited before it.
const targetCafe = 'Pedres Café';
const earlierCafes = ['Tierra Vega Café', 'Bean and Hops Coffee'];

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

// ------------------------------------------------------------ recording

/// Streams frames to ffmpeg, or writes a PNG every half second in probe
/// mode.
class FrameSink {
  FrameSink._(this._ffmpeg, this._probeDir);

  static Future<FrameSink> open(
    String outDir,
    int fps, {
    required bool probe,
    required String fileName,
    String size = '1080x1920',
  }) async {
    Directory(outDir).createSync(recursive: true);
    if (probe) {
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
      size,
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
      p.join(outDir, fileName),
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

Future<void> loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final file in files) {
    final bytes = File(file).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

/// A stand-in photo when no real one is supplied: a soft two-tone gradient.
Uint8List standInPhoto(int seed) {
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
List<Uint8List> adPhotos(int count) {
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
          ? standInPhoto(i)
          : files[i % files.length].readAsBytesSync(),
  ];
}

/// Copies tiles from build/ad/tiles/ into the app's tile cache, so the map
/// draws real OpenStreetMap ground with no network.
Future<int> seedTiles(MapTileStore store) async {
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

// ------------------------------------------------------------ the world

/// The person's phone for the ad: fonts, an in-memory database with their
/// earlier moments, the map tiles, and the bundled place book.
///
/// Create and close it inside `tester.runAsync`.
class AdWorld {
  AdWorld._({
    required this.documents,
    required this.database,
    required this.repository,
    required this.photoStore,
    required this.tileStore,
    required this.placeBook,
    required this.target,
    required this.capturedPhoto,
    required this.photos,
  });

  final Directory documents;
  final WarangDatabase database;
  final WarangRepository repository;
  final PhotoStore photoStore;
  final MapTileStore tileStore;
  final PlaceBook placeBook;

  /// The cafe the new visit happens at.
  final BookPlace target;

  /// What the camera returns when the capture button is pressed.
  final File capturedPhoto;

  /// The photos behind every pin, real ones when supplied.
  final List<Uint8List> photos;

  static Future<AdWorld> create() async {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
    final fonts = p.join(Directory.current.path, 'assets', 'fonts');
    await loadFont('Bagel Fat One', [p.join(fonts, 'BagelFatOne-Regular.ttf')]);
    await loadFont('Atkinson Hyperlegible Next', [
      p.join(fonts, 'AtkinsonHyperlegibleNext-Regular.ttf'),
      p.join(fonts, 'AtkinsonHyperlegibleNext-SemiBold.ttf'),
      p.join(fonts, 'AtkinsonHyperlegibleNext-Bold.ttf'),
    ]);
    await loadFont('Shantell Sans', [p.join(fonts, 'ShantellSans-Medium.ttf')]);
    await loadFont('WarangIcons', [p.join(fonts, 'WarangIcons.ttf')]);

    final documents = Directory.systemTemp.createTempSync('warang_ad_');
    final database = WarangDatabase.memory();
    final photoStore = PhotoStore(documentsDirectory: documents);
    final repository = WarangRepository(database, photoStore: photoStore);
    await repository.initialize();
    final tileStore = MapTileStore(databasePath: sqflite.inMemoryDatabasePath);
    final tiles = await seedTiles(tileStore);
    stdout.writeln('ad: $tiles map tiles seeded');
    // A copy, so opening the book never touches the bundled asset.
    final placeBook = PlaceBook.openFile(
      File(
        'assets/place_book/place_book.sqlite',
      ).copySync(p.join(documents.path, 'place_book.sqlite')),
    );

    await repository.setName('Len');
    final photos = adPhotos(16);

    // Real Kalibo cafes from the bundled place book: two earlier visits on
    // two days, so the third visit, at [targetCafe], reaches the first
    // Cafe stamp, "Kape lover".
    Future<BookPlace> cafe(String name) async => (await placeBook.search(
      name,
    )).firstWhere((place) => place.name == name && place.town == 'Kalibo');
    final earlier = [for (final name in earlierCafes) await cafe(name)];
    final target = await cafe(targetCafe);
    var index = 0;
    Future<void> addMoment(
      double lat,
      double lon,
      DateTime at, {
      BookPlace? place,
    }) async {
      final stored = await photoStore.storeBytesAsset(photos[index++ % 16]);
      await repository.addMoment(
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
    await tileStore.saveCamera(kalibo, 15);

    final capturedPhoto = File(p.join(documents.path, 'kape.jpg'))
      ..writeAsBytesSync(photos[2]);
    return AdWorld._(
      documents: documents,
      database: database,
      repository: repository,
      photoStore: photoStore,
      tileStore: tileStore,
      placeBook: placeBook,
      target: target,
      capturedPhoto: capturedPhoto,
      photos: photos,
    );
  }

  /// The app's providers, pointed at this world: the person stands at
  /// [target] and the camera returns [capturedPhoto].
  List<Override> get overrides => [
    repositoryProvider.overrideWithValue(repository),
    mapTileStoreProvider.overrideWithValue(tileStore),
    placeBookProvider.overrideWith(() => _ReadyPlaceBookNotifier(placeBook)),
    locationReaderProvider.overrideWithValue(
      () async =>
          LocationFix(latitude: target.latitude, longitude: target.longitude),
    ),
    cameraPickerProvider.overrideWithValue(
      () async => XFile(capturedPhoto.path),
    ),
  ];

  Future<void> close() async {
    await placeBook.close();
    await tileStore.close();
    repository.dispose();
    await database.close();
  }
}
