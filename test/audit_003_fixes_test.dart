import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warang/app/app.dart';
import 'package:warang/app/device_providers.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/core/models.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/places/place_book.dart';
import 'package:warang/data/places/place_book_installer.dart';
import 'package:warang/data/repository.dart';
import 'package:warang/features/capture/capture_screen.dart';
import 'package:warang/features/home_tab/trip_photo.dart';
import 'package:warang/features/map/map_tile_store.dart';
import 'package:warang/features/map/warang_map.dart';

class _ReadyBook extends PlaceBookNotifier {
  _ReadyBook(this._book);
  final PlaceBook _book;

  @override
  PlaceBookState build() => PlaceBookState.ready(_book);
}

void main() {
  late Directory documents;

  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('warang-audit-003-');
  });

  tearDown(() async {
    // Windows keeps a decoded image open for a moment; the OS clears temp.
    try {
      await documents.delete(recursive: true);
    } on FileSystemException catch (_) {}
  });

  Future<void> realWait(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }

  test('F-02: a location timeout reaches the caller', () async {
    final container = ProviderContainer(
      overrides: [
        locationPermissionProvider.overrideWithValue(
          () async => throw TimeoutException('slow fix'),
        ),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(locationReaderProvider)(),
      throwsA(isA<TimeoutException>()),
    );
  });

  testWidgets('F-02: a capture goes on when the location times out', (
    tester,
  ) async {
    final database = WarangDatabase.memory();
    final repository = WarangRepository(
      database,
      photoStore: PhotoStore(documentsDirectory: documents),
    );
    await tester.runAsync(repository.initialize);
    addTearDown(() async {
      repository.dispose();
      await database.close();
    });
    final photo = File(p.join(documents.path, 'shot.jpg'))
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: 40, height: 30)));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repository),
          locationReaderProvider.overrideWithValue(
            () async => throw TimeoutException('slow fix'),
          ),
        ],
        child: MaterialApp(
          theme: buildWarangTheme(Brightness.light),
          home: CaptureScreen(initialPhoto: XFile(photo.path)),
        ),
      ),
    );
    await realWait(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('F-03: an interrupted map move leaves no listener behind', (
    tester,
  ) async {
    final tileStore = MapTileStore(databasePath: sqflite.inMemoryDatabasePath);
    addTearDown(() => tester.runAsync(tileStore.close));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: Scaffold(
          body: WarangMapSurface(
            moments: const [],
            selectedId: null,
            palette: MapPalette.light,
            dark: false,
            tileStore: tileStore,
            onMomentTap: (_) {},
            checkLocation: ({onRationale}) async => LocationPermission.denied,
          ),
        ),
      ),
    );
    await realWait(tester);
    final map = tester.state<WarangMapSurfaceState>(
      find.byType(WarangMapSurface),
    );
    for (final point in const [LatLng(10, 120), LatLng(11, 121)]) {
      map.moveToPlace(point);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
    }
    map.moveToPlace(const LatLng(12, 122));
    await tester.pump();

    var moves = 0;
    final subscription =
        MapController.of(
          tester.element(find.byType(TileLayer).first),
        ).mapEventStream.listen((event) {
          if (event is MapEventMove) moves++;
        });
    addTearDown(subscription.cancel);
    await tester.pump(const Duration(milliseconds: 60));

    expect(moves, 1);
    // Let the move and the camera save finish before the test ends.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('F-04: switching off thumbnail loads the full photo', (
    tester,
  ) async {
    File(
      p.join(documents.path, 'full.jpg'),
    ).writeAsBytesSync(img.encodeJpg(img.Image(width: 8, height: 8)));
    File(
      p.join(documents.path, 'thumb.jpg'),
    ).writeAsBytesSync(img.encodeJpg(img.Image(width: 4, height: 4)));
    final store = PhotoStore(documentsDirectory: documents);
    final moment = Moment(
      id: 'm',
      tripId: 't',
      capturedAt: DateTime(2026),
      relPath: 'full.jpg',
      thumbRelPath: 'thumb.jpg',
    );
    Widget host({required bool thumbnail}) => MaterialApp(
      theme: buildWarangTheme(Brightness.light),
      home: MomentPhoto(
        moment: moment,
        photoStore: store,
        thumbnail: thumbnail,
      ),
    );
    String shownFile() {
      var provider = tester.widget<Image>(find.byType(Image)).image;
      if (provider is ResizeImage) provider = provider.imageProvider;
      return p.basename((provider as FileImage).file.path);
    }

    await tester.pumpWidget(host(thumbnail: true));
    await realWait(tester);
    expect(shownFile(), 'thumb.jpg');

    await tester.pumpWidget(host(thumbnail: false));
    await realWait(tester);
    expect(shownFile(), 'full.jpg');
  });

  testWidgets('F-05: a failing place book gives no suggestion, not an error', (
    tester,
  ) async {
    final database = WarangDatabase.memory();
    final repository = WarangRepository(
      database,
      photoStore: PhotoStore(documentsDirectory: documents),
    );
    await tester.runAsync(repository.initialize);
    // No places table, so the lookup throws.
    late final PlaceBook book;
    await tester.runAsync(() async {
      book = await PlaceBook.memory(
        schemaSql:
            'CREATE TABLE meta (key TEXT, value TEXT);'
            'CREATE VIRTUAL TABLE places_fts USING fts5(name);',
        places: const [],
      );
    });
    addTearDown(() async {
      await tester.runAsync(book.close);
      repository.dispose();
      await database.close();
    });
    final photo = File(p.join(documents.path, 'shot.jpg'))
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: 40, height: 30)));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repository),
          placeBookProvider.overrideWith(() => _ReadyBook(book)),
          locationReaderProvider.overrideWithValue(
            () async =>
                const LocationFix(latitude: 11.9686, longitude: 121.918),
          ),
        ],
        child: MaterialApp(
          theme: buildWarangTheme(Brightness.light),
          home: CaptureScreen(initialPhoto: XFile(photo.path)),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await realWait(tester);
    }

    expect(tester.takeException(), isNull);
  });

  test('F-07: the declared place book size matches the bundled asset', () {
    const spec = PlaceBookAssetSpec.bundled;

    expect(File(spec.assetKey).lengthSync(), spec.expectedBytes);
  });
}
