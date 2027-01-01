import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:latlong2/latlong.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warang/app/app.dart';
import 'package:warang/app/app_state.dart';
import 'package:warang/app/device_providers.dart';
import 'package:warang/app/shell/app_shell.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/places/place_book.dart';
import 'package:warang/data/places/place_book_installer.dart';
import 'package:warang/data/repository.dart';
import 'package:warang/features/directions/directions_card.dart';
import 'package:warang/features/directions/route_source.dart';
import 'package:warang/features/map/map_tile_store.dart';
import 'package:warang/features/map/warang_map.dart';

import 'support/place_book_fixture.dart';

class _ReadyBook extends PlaceBookNotifier {
  _ReadyBook(this._book);
  final PlaceBook _book;

  @override
  PlaceBookState build() => PlaceBookState.ready(_book);
}

/// Answers every request with a plain two-point road route.
class _FakeRoutes implements RouteSource {
  @override
  Future<RouteResult> route({
    required LatLng from,
    required LatLng to,
    required TravelMode mode,
  }) async => RouteResult(
    points: [from, to],
    metres: 2400,
    seconds: 1800,
    isStraightLine: false,
  );

  @override
  void dispose() {}
}

void main() {
  late Directory tempDir;
  late WarangDatabase db;
  late WarangRepository repo;
  late MapTileStore tileStore;
  late PlaceBook book;

  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('warang_map_places_');
    db = WarangDatabase.memory();
    repo = WarangRepository(
      db,
      photoStore: PhotoStore(documentsDirectory: tempDir),
    );
    await repo.initialize();
    await repo.setName('Len');
    tileStore = MapTileStore(databasePath: sqflite.inMemoryDatabasePath);
    book = await openFixturePlaceBook();
  });

  tearDown(() async {
    await book.close();
    await tileStore.close();
    repo.dispose();
    await db.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget host({bool disableAnimations = false, LatLng? userLocation}) =>
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          mapTileStoreProvider.overrideWithValue(tileStore),
          placeBookProvider.overrideWith(() => _ReadyBook(book)),
          if (userLocation != null) ...[
            locationReaderProvider.overrideWithValue(
              () async => LocationFix(
                latitude: userLocation.latitude,
                longitude: userLocation.longitude,
              ),
            ),
            routeSourceProvider.overrideWithValue(_FakeRoutes()),
          ],
        ],
        child: MaterialApp(
          theme: buildWarangTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: disableAnimations),
            child: child!,
          ),
          home: const AppShell(),
        ),
      );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the offline notice stays away while the map is visible', (
    tester,
  ) async {
    phone(tester);
    final bytes = img.encodePng(img.Image(width: 256, height: 256));
    const cafe = LatLng(11.7086, 122.3643);
    // Every zoom but 16, which the notice used to ask for alone.
    await tester.runAsync(() async {
      for (var z = 2; z <= 18; z++) {
        if (z == 16) continue;
        final at = tileCoordsForLatLng(cafe, z);
        await tileStore.put(
          MapTileRecord(
            z: z,
            x: at.x,
            y: at.y,
            layerId: 'osm-standard',
            bytes: bytes,
            fetchedAt: DateTime.now(),
          ),
        );
      }
    });
    await tester.pumpWidget(host());
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Find a place'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Kape');
    await settle(tester);
    await tester.tap(find.text('Kape ni Juan'));
    await settle(tester);

    final map = tester.state<WarangMapSurfaceState>(
      find.byType(WarangMapSurface),
    );
    // On a zoom whose tile is missing, the notice shows.
    map.moveToCoordinate(cafe.latitude, cafe.longitude, 16);
    await settle(tester);
    await settle(tester);
    expect(find.text('Map not saved here yet'), findsOneWidget);
    // On one that is there, it goes.
    map.moveToCoordinate(cafe.latitude, cafe.longitude, 15);
    await settle(tester);
    await settle(tester);
    expect(find.text('Map not saved here yet'), findsNothing);
  });

  testWidgets('the directions card and toasts clear the map buttons', (
    tester,
  ) async {
    phone(tester);
    tester.view.padding = const FakeViewPadding(bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    await tester.pumpWidget(host(userLocation: const LatLng(11.6, 122.3)));
    await settle(tester);
    final buttons = tester.getRect(find.byTooltip('Recenter'));

    showWarangSnackBar(
      tester.element(find.byType(WarangMapSurface)),
      'Moment deleted',
    );
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    final toast = tester.getRect(find.byType(WarangToast));
    expect(toast.bottom, lessThanOrEqualTo(buttons.top));
    // Close above them, so it still reads as part of the map's controls.
    expect(buttons.top - toast.bottom, lessThan(16));
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);

    await tester.tap(find.bySemanticsLabel('Find a place'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Kape');
    await settle(tester);
    await tester.tap(find.text('Kape ni Juan'));
    await settle(tester);
    await tester.tap(find.byTooltip('Directions'));
    await settle(tester);
    expect(
      tester.getRect(find.byType(DirectionsCard)).bottom,
      lessThanOrEqualTo(buttons.top),
    );
    // Let the tile reads that the last camera move started come to an end.
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets(
    'Find a place pill opens search, moves map, and shows offline notice (REQ-007, REQ-008)',
    (tester) async {
      phone(tester);
      await tester.pumpWidget(host());
      await settle(tester);

      final pill = find.bySemanticsLabel('Find a place');
      expect(pill, findsOneWidget);
      expect(tester.getSize(pill).height, greaterThanOrEqualTo(48));

      await tester.tap(pill);
      await settle(tester);
      expect(find.text('Search places in the Philippines'), findsWidgets);

      await tester.enterText(find.byType(TextField).last, 'Kape');
      await settle(tester);
      await tester.tap(find.text('Kape ni Juan'));
      await settle(tester);

      // Marker shows place name and offline notice (empty tile store).
      expect(find.text('Kape ni Juan'), findsOneWidget);
      expect(find.text('Map not saved here yet'), findsOneWidget);

      final mapState = tester.state<WarangMapSurfaceState>(
        find.byType(WarangMapSurface),
      );
      expect(mapState.center.latitude, closeTo(11.7086, 0.001));
      expect(mapState.center.longitude, closeTo(122.3643, 0.001));

      // Closing removes the marker.
      await tester.tap(find.byTooltip('Close place marker'));
      await settle(tester);
      expect(find.text('Kape ni Juan'), findsNothing);
    },
  );

  // Kape ni Juan is at 11.7086, 122.3643, so each start puts the place at a
  // different edge of the fitted route.
  for (final (edge, start) in const [
    ('right', LatLng(11.7090, 122.3443)),
    ('left', LatLng(11.7082, 122.3843)),
    ('top', LatLng(11.6786, 122.3640)),
    ('bottom', LatLng(11.7386, 122.3646)),
  ]) {
    testWidgets(
      'place pin and label stay on screen with a route ending at the $edge edge',
      (tester) async {
        phone(tester);
        await tester.pumpWidget(
          host(disableAnimations: true, userLocation: start),
        );
        await settle(tester);
        await tester.tap(find.bySemanticsLabel('Find a place'));
        await settle(tester);
        await tester.enterText(find.byType(TextField).last, 'Kape');
        await settle(tester);
        await tester.tap(find.text('Kape ni Juan'));
        await settle(tester);
        await tester.tap(find.byTooltip('Directions'));
        await settle(tester);
        expect(find.byType(DirectionsCard), findsOneWidget);

        final pill = tester.getRect(find.bySemanticsLabel('Find a place'));
        final card = tester.getRect(find.byType(DirectionsCard));
        void expectLabelInView() {
          final close = tester.getRect(find.byTooltip('Close place marker'));
          final name = tester.getRect(
            find.descendant(
              of: find.byType(WarangMapSurface),
              matching: find.text('Kape ni Juan'),
            ),
          );
          expect(name.left, greaterThanOrEqualTo(12));
          expect(close.right, lessThanOrEqualTo(390 - 12));
          expect(close.top, greaterThanOrEqualTo(pill.bottom));
          expect(close.bottom, lessThanOrEqualTo(card.top));
        }

        // With the card open, the place is a pin; the card has the name.
        expect(find.byTooltip('Close place marker'), findsNothing);
        final pin = tester.getRect(find.byType(WarangPlacePin));
        expect(pin.left, greaterThanOrEqualTo(0));
        expect(pin.right, lessThanOrEqualTo(390));
        expect(pin.top, greaterThanOrEqualTo(pill.bottom));
        expect(pin.bottom, lessThanOrEqualTo(card.top));

        // Closing the card keeps the camera, so the label must still fit and
        // its close button must still work.
        await tester.tap(find.byTooltip('Close directions'));
        await settle(tester);
        expect(find.byType(DirectionsCard), findsNothing);
        expectLabelInView();
        await tester.tap(find.byTooltip('Close place marker'));
        await settle(tester);
        expect(find.text('Kape ni Juan'), findsNothing);
      },
    );
  }

  testWidgets('reduced motion jumps to chosen place with no animation frames', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(host(disableAnimations: true));
    await settle(tester);

    await tester.tap(find.bySemanticsLabel('Find a place'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'White');
    await settle(tester);
    await tester.tap(find.text('White Beach'));
    await tester.pump();

    final mapState = tester.state<WarangMapSurfaceState>(
      find.byType(WarangMapSurface),
    );
    // Under reduced motion, the map jumps immediately on the first frame.
    expect(mapState.center.latitude, closeTo(11.9618, 0.001));
    expect(mapState.center.longitude, closeTo(121.9242, 0.001));

    await settle(tester);
    mapState.moveToPlace(const LatLng(14.5915, 120.9736));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(mapState.center.latitude, closeTo(14.5915, 0.001));
    expect(mapState.center.longitude, closeTo(120.9736, 0.001));
    await settle(tester);
  });

  testWidgets(
    'placement search attaches place on confirm and drops it after pan (REQ-009)',
    (tester) async {
      phone(tester);
      final moment = (await tester.runAsync(
        () => repo.addMoment(caption: 'Needs a pin'),
      ))!;

      await tester.pumpWidget(host());
      await settle(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AppShell)),
      );
      container.read(placingMomentProvider.notifier).start(moment.id);
      await settle(tester);

      // Search pill is hidden during placement; placement search button is shown.
      expect(find.bySemanticsLabel('Find a place'), findsNothing);
      await tester.tap(find.byTooltip('Search for a place'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, 'Kape');
      await settle(tester);
      await tester.tap(find.text('Kape ni Juan'));
      await settle(tester);
      await tester.tap(find.text('Confirm'));
      await settle(tester);

      final placed = repo.moments.single;
      expect(placed.latitude, closeTo(11.7086, 0.001));
      expect(placed.longitude, closeTo(122.3643, 0.001));
      expect(placed.placeLabel, 'Kape ni Juan');

      // Now place a second moment, search, pan away, and confirm -> no place attached.
      final moment2 = (await tester.runAsync(
        () => repo.addMoment(caption: 'Panned away'),
      ))!;
      container.read(selectedMomentProvider.notifier).clear();
      container.read(placingMomentProvider.notifier).start(moment2.id);
      await settle(tester);

      await tester.tap(find.byTooltip('Search for a place'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, 'White');
      await settle(tester);
      await tester.tap(find.text('White Beach'));
      await settle(tester);

      // Pan the map away before confirming.
      await tester.drag(find.byType(WarangMapSurface), const Offset(80, 60));
      await settle(tester);
      await tester.tap(find.text('Confirm'));
      await settle(tester);

      final panned = repo.moments.firstWhere((m) => m.id == moment2.id);
      expect(panned.latitude, isNotNull);
      expect(panned.placeId, isNull);
    },
  );

  testWidgets(
    'category filter row filters map pins and resets on All (REQ-020)',
    (tester) async {
      phone(tester);
      final cafe = (await tester.runAsync(
        () => book.search('Kape ni Juan'),
      ))!.first;
      final beach = (await tester.runAsync(
        () => book.search('White Beach'),
      ))!.first;
      await tester.runAsync(() async {
        await repo.addMoment(
          caption: 'Coffee stop',
          latitude: cafe.latitude,
          longitude: cafe.longitude,
          place: cafe,
        );
        await repo.addMoment(
          caption: 'Beach day',
          latitude: beach.latitude,
          longitude: beach.longitude,
          place: beach,
        );
        await tileStore.saveCamera(const LatLng(11.83, 122.14), 10);
      });

      await tester.pumpWidget(host());
      await settle(tester);

      expect(find.widgetWithText(WarangChip, 'All'), findsOneWidget);
      expect(find.widgetWithText(WarangChip, 'Cafe'), findsOneWidget);
      expect(find.widgetWithText(WarangChip, 'Beach'), findsOneWidget);
      expect(find.byType(WarangPhotoPin), findsNWidgets(2));

      // Filter to Cafe -> only 1 pin visible.
      await tester.tap(find.widgetWithText(WarangChip, 'Cafe'));
      await settle(tester);
      expect(find.byType(WarangPhotoPin), findsNWidgets(1));

      // Tap All -> both pins return.
      await tester.tap(find.widgetWithText(WarangChip, 'All'));
      await settle(tester);
      expect(find.byType(WarangPhotoPin), findsNWidgets(2));
    },
  );
}
