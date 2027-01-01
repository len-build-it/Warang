import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/data/places/place_book.dart';
import 'package:warang/features/directions/directions_card.dart';
import 'package:warang/features/directions/directions_controller.dart';
import 'package:warang/features/directions/route_source.dart';
import 'package:warang/features/map/map_tile_store.dart';
import 'package:warang/features/map/warang_map.dart';
import 'package:warang/features/settings/about_screen.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  const kaliboAirport = BookPlace(
    osmRef: 'node/kalibo-airport',
    name: 'Kalibo International Airport',
    category: 'transport',
    latitude: 11.6794,
    longitude: 122.3762,
  );
  const routePoints = [
    LatLng(11.7109, 122.3652),
    LatLng(11.6950, 122.3705),
    LatLng(11.6794, 122.3762),
  ];

  testWidgets('REQ-001: place marker offers 48 dp Directions control', (
    tester,
  ) async {
    final tileStore = MapTileStore(databasePath: sqflite.inMemoryDatabasePath);
    addTearDown(() => tester.runAsync(tileStore.close));
    var tapped = false;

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
            markedPlace: kaliboAirport,
            onClearMarkedPlace: () {},
            onDirections: () => tapped = true,
          ),
        ),
      ),
    );
    await tester.pump();
    final mapState = tester.state<WarangMapSurfaceState>(
      find.byType(WarangMapSurface),
    );
    mapState.moveToCoordinate(
      kaliboAirport.latitude,
      kaliboAirport.longitude,
      15,
    );
    await tester.pump();

    final button = find.byTooltip('Directions');
    expect(button, findsOneWidget);
    final size = tester.getSize(button);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));

    await tester.tap(button);
    expect(tapped, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'REQ-004: road route draws solid polyline and camera bounds contain every point',
    (tester) async {
      final tileStore = MapTileStore(
        databasePath: sqflite.inMemoryDatabasePath,
      );
      addTearDown(() => tester.runAsync(tileStore.close));

      const roadRoute = RouteResult(
        points: routePoints,
        metres: 2430,
        seconds: 1860,
        isStraightLine: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildWarangTheme(Brightness.light),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              disableAnimations: true,
            ),
            child: Scaffold(
              body: WarangMapSurface(
                moments: const [],
                selectedId: null,
                palette: MapPalette.light,
                dark: false,
                tileStore: tileStore,
                onMomentTap: (_) {},
                markedPlace: kaliboAirport,
                route: roadRoute,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
      expect(layer.polylines, hasLength(1));
      expect(layer.polylines.single.points, routePoints);
      expect(layer.polylines.single.pattern, const StrokePattern.solid());

      final mapState = tester.state<WarangMapSurfaceState>(
        find.byType(WarangMapSurface),
      );
      mapState.fitRouteBounds(routePoints);
      await tester.pump();

      final bounds = mapState.visibleBounds;
      for (final point in routePoints) {
        expect(bounds.contains(point), isTrue);
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('REQ-005: summary card shows distance, time, mode, and source', (
    tester,
  ) async {
    TravelMode? switched;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: Scaffold(
          body: DirectionsCard(
            state: const DirectionsState(
              status: DirectionsStatus.road,
              mode: TravelMode.walk,
              place: kaliboAirport,
              route: RouteResult(
                points: routePoints,
                metres: 2430,
                seconds: 1860,
                isStraightLine: false,
              ),
            ),
            onModeChanged: (mode) => switched = mode,
            onRetry: () {},
            onOpenLocationSettings: () {},
            onClose: () {},
          ),
        ),
      ),
    );

    expect(find.text('2.4 km'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
    expect(find.text('min'), findsOneWidget);
    expect(find.bySemanticsLabel('about 31 min, 2.4 km'), findsOneWidget);
    expect(find.text('Route © OpenStreetMap (OSRM)'), findsOneWidget);
    expect(find.text('Walk'), findsOneWidget);
    expect(find.text('Drive'), findsOneWidget);

    await tester.tap(find.text('Drive'));
    expect(switched, TravelMode.drive);
  });

  test('the stub splits a long time into hours and minutes', () {
    expect(routeTimeParts(20), ('1', 'min'));
    expect(routeTimeParts(1860), ('31', 'min'));
    expect(routeTimeParts(3600), ('1 h', ''));
    expect(routeTimeParts(4800), ('1 h', '20 min'));
  });

  for (final status in DirectionsStatus.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('the ticket fits for ${status.name} at $scale text', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final hasRoute =
            status == DirectionsStatus.road ||
            status == DirectionsStatus.fallback;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildWarangTheme(Brightness.dark),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: DirectionsCard(
                    state: DirectionsState(
                      status: status,
                      mode: TravelMode.walk,
                      place: kaliboAirport,
                      route: hasRoute
                          ? RouteResult(
                              points: routePoints,
                              metres: 124300,
                              seconds: status == DirectionsStatus.road
                                  ? 92000
                                  : null,
                              isStraightLine:
                                  status == DirectionsStatus.fallback,
                            )
                          : null,
                    ),
                    onModeChanged: (_) {},
                    onRetry: () {},
                    onOpenLocationSettings: () {},
                    onClose: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final close = tester.getSize(find.byTooltip('Close directions'));
        expect(close.shortestSide, greaterThanOrEqualTo(48));
      });
    }
  }

  testWidgets('with directions open the place is a pin without its label', (
    tester,
  ) async {
    final tileStore = MapTileStore(databasePath: sqflite.inMemoryDatabasePath);
    addTearDown(() => tester.runAsync(tileStore.close));
    Widget map({required bool asPin}) => MaterialApp(
      theme: buildWarangTheme(Brightness.light),
      home: Scaffold(
        body: WarangMapSurface(
          moments: const [],
          selectedId: null,
          palette: MapPalette.light,
          dark: false,
          tileStore: tileStore,
          onMomentTap: (_) {},
          markedPlace: kaliboAirport,
          markedPlaceAsPin: asPin,
        ),
      ),
    );
    await tester.pumpWidget(map(asPin: false));
    await tester.pump();
    tester
        .state<WarangMapSurfaceState>(find.byType(WarangMapSurface))
        .moveToPlace(kaliboAirport.latLng, zoom: 15);
    // The camera moves there over a moment.
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(kaliboAirport.name), findsOneWidget);
    expect(find.byType(WarangPlacePin), findsNothing);

    await tester.pumpWidget(map(asPin: true));
    await tester.pump();
    expect(find.text(kaliboAirport.name), findsNothing);
    // The tip of the pin is the place, in the middle of the map.
    final pin = tester.getRect(find.byType(WarangPlacePin));
    final centre = tester.getCenter(find.byType(WarangMapSurface));
    expect(pin.bottomCenter.dx, closeTo(centre.dx, 1));
    expect(pin.bottomCenter.dy, closeTo(centre.dy, 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('REQ-007 & REQ-008: fallback card messages and dashed line', (
    tester,
  ) async {
    final tileStore = MapTileStore(databasePath: sqflite.inMemoryDatabasePath);
    addTearDown(() => tester.runAsync(tileStore.close));
    var retried = false;

    const fallbackRoute = RouteResult(
      points: [LatLng(11.7109, 122.3652), LatLng(11.6794, 122.3762)],
      metres: 3700,
      seconds: null,
      isStraightLine: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.dark),
        home: Scaffold(
          body: Stack(
            children: [
              WarangMapSurface(
                moments: const [],
                selectedId: null,
                palette: MapPalette.dark,
                dark: true,
                tileStore: tileStore,
                onMomentTap: (_) {},
                route: fallbackRoute,
              ),
              DirectionsCard(
                state: const DirectionsState(
                  status: DirectionsStatus.fallback,
                  mode: TravelMode.drive,
                  place: kaliboAirport,
                  route: fallbackRoute,
                  failureReason: RouteFailureReason.offline,
                ),
                onModeChanged: (_) {},
                onRetry: () => retried = true,
                onOpenLocationSettings: () {},
                onClose: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(layer.polylines.single.pattern, isNot(const StrokePattern.solid()));
    expect(find.text('Straight line, not a road route'), findsOneWidget);
    expect(find.bySemanticsLabel('3.7 km'), findsOneWidget);
    expect(find.text(DirectionsCard.sourceAttribution), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: Scaffold(
          body: DirectionsCard(
            state: const DirectionsState(
              status: DirectionsStatus.fallback,
              mode: TravelMode.drive,
              place: kaliboAirport,
              route: fallbackRoute,
              failureReason: RouteFailureReason.noRoute,
            ),
            onModeChanged: (_) {},
            onRetry: () {},
            onOpenLocationSettings: () {},
            onClose: () {},
          ),
        ),
      ),
    );
    expect(
      find.text('No road route found. Straight line shown.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('REQ-012: About screen names OSRM service and what is sent', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: const AboutScreen(),
      ),
    );
    await tester.pump();

    expect(find.textContaining('routing.openstreetmap.de'), findsOneWidget);
    expect(find.textContaining('only the start point'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
