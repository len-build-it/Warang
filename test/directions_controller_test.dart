import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:warang/app/device_providers.dart';
import 'package:warang/data/places/place_book.dart';
import 'package:warang/features/directions/directions_controller.dart';
import 'package:warang/features/directions/route_source.dart';

class _FakeRouteSource implements RouteSource {
  int callCount = 0;
  final List<TravelMode> requestedModes = [];
  Future<RouteResult> Function(LatLng from, LatLng to, TravelMode mode)?
  handler;

  @override
  Future<RouteResult> route({
    required LatLng from,
    required LatLng to,
    required TravelMode mode,
  }) {
    callCount++;
    requestedModes.add(mode);
    final fn = handler;
    if (fn != null) return fn(from, to, mode);
    return Future.value(
      RouteResult(
        points: [from, to],
        metres: 2430,
        seconds: 1860,
        isStraightLine: false,
      ),
    );
  }

  @override
  void dispose() {}
}

void main() {
  const destination = BookPlace(
    osmRef: 'node/kalibo-airport',
    name: 'Kalibo International Airport',
    category: 'transport',
    latitude: 11.6794,
    longitude: 122.3762,
  );
  const kaliboCathedral = LocationFix(latitude: 11.7109, longitude: 122.3652);

  test(
    'REQ-002: zero requests until request() and one more on switchMode()',
    () async {
      final source = _FakeRouteSource();
      final controller = DirectionsController(
        readLocation: () async => kaliboCathedral,
        readRouteSource: () => source,
      );
      addTearDown(controller.dispose);

      expect(controller.state.status, DirectionsStatus.idle);
      expect(source.callCount, 0);

      await controller.request(destination);
      expect(source.callCount, 1);
      expect(source.requestedModes, [TravelMode.walk]);
      expect(controller.state.status, DirectionsStatus.road);
      expect(controller.state.route?.isStraightLine, isFalse);

      await controller.switchMode(TravelMode.drive);
      expect(source.callCount, 2);
      expect(source.requestedModes, [TravelMode.walk, TravelMode.drive]);
      expect(controller.state.mode, TravelMode.drive);
      expect(controller.state.status, DirectionsStatus.road);
    },
  );

  test(
    'REQ-009: null location sends zero requests and enters noLocation',
    () async {
      final source = _FakeRouteSource();
      final controller = DirectionsController(
        readLocation: () async => null,
        readRouteSource: () => source,
      );
      addTearDown(controller.dispose);

      await controller.request(destination);
      expect(source.callCount, 0);
      expect(controller.state.status, DirectionsStatus.noLocation);
      expect(controller.state.route, isNull);
    },
  );

  test(
    'location timeout sends zero requests and enters locationTimeout',
    () async {
      final source = _FakeRouteSource();
      final controller = DirectionsController(
        readLocation: () =>
            Future<LocationFix?>.error(TimeoutException('slow')),
        readRouteSource: () => source,
      );
      addTearDown(controller.dispose);

      await controller.request(destination);
      expect(source.callCount, 0);
      expect(controller.state.status, DirectionsStatus.locationTimeout);
    },
  );

  test('alreadyHere under 50 m sends zero requests', () async {
    final source = _FakeRouteSource();
    final controller = DirectionsController(
      readLocation: () async => LocationFix(
        latitude: destination.latitude + 0.0001,
        longitude: destination.longitude,
      ),
      readRouteSource: () => source,
    );
    addTearDown(controller.dispose);

    await controller.request(destination);
    expect(source.callCount, 0);
    expect(controller.state.status, DirectionsStatus.alreadyHere);
    expect(controller.state.route, isNull);
  });

  test(
    'REQ-007 & REQ-008: every RouteFailure falls back to straight line with reason',
    () async {
      for (final reason in RouteFailureReason.values) {
        final source = _FakeRouteSource()
          ..handler = (_, _, _) => Future.error(RouteFailure(reason));
        final controller = DirectionsController(
          readLocation: () async => kaliboCathedral,
          readRouteSource: () => source,
        );
        addTearDown(controller.dispose);

        await controller.request(destination);
        expect(controller.state.status, DirectionsStatus.fallback);
        expect(controller.state.failureReason, reason);
        expect(controller.state.route?.isStraightLine, isTrue);
        expect(controller.state.route?.seconds, isNull);
        expect(controller.state.route?.points, hasLength(2));
      }
    },
  );

  test(
    'REQ-010: clear() resets to idle and drops in-flight response',
    () async {
      final pending = Completer<RouteResult>();
      final source = _FakeRouteSource()..handler = (_, _, _) => pending.future;
      final controller = DirectionsController(
        readLocation: () async => kaliboCathedral,
        readRouteSource: () => source,
      );
      addTearDown(controller.dispose);

      final inFlight = controller.request(destination);
      await Future<void>.microtask(() {});
      expect(controller.state.status, DirectionsStatus.routing);

      controller.clear();
      expect(controller.state.status, DirectionsStatus.idle);
      expect(controller.state.route, isNull);

      pending.complete(
        const RouteResult(
          points: [LatLng(11.71, 122.36), LatLng(11.68, 122.37)],
          metres: 5000,
          seconds: 4000,
          isStraightLine: false,
        ),
      );
      await inFlight;
      expect(controller.state.status, DirectionsStatus.idle);
      expect(controller.state.route, isNull);
    },
  );

  test(
    'REQ-011: switching mode mid-request drops the older response',
    () async {
      final walkCompleter = Completer<RouteResult>();
      final driveCompleter = Completer<RouteResult>();
      final source = _FakeRouteSource()
        ..handler = (_, _, mode) => mode == TravelMode.walk
            ? walkCompleter.future
            : driveCompleter.future;
      final controller = DirectionsController(
        readLocation: () async => kaliboCathedral,
        readRouteSource: () => source,
      );
      addTearDown(controller.dispose);

      final walkFuture = controller.request(destination, mode: TravelMode.walk);
      await Future<void>.microtask(() {});
      expect(controller.state.status, DirectionsStatus.routing);

      final driveFuture = controller.switchMode(TravelMode.drive);
      await Future<void>.microtask(() {});

      // Drive finishes first, then the stale Walk response arrives later.
      driveCompleter.complete(
        const RouteResult(
          points: [LatLng(11.71, 122.36), LatLng(11.68, 122.37)],
          metres: 5081,
          seconds: 449,
          isStraightLine: false,
        ),
      );
      await driveFuture;
      expect(controller.state.status, DirectionsStatus.road);
      expect(controller.state.mode, TravelMode.drive);
      expect(controller.state.route?.metres, 5081);

      walkCompleter.complete(
        const RouteResult(
          points: [LatLng(11.71, 122.36), LatLng(11.68, 122.37)],
          metres: 5008,
          seconds: 4010,
          isStraightLine: false,
        ),
      );
      await walkFuture;
      // Stale Walk result must be ignored.
      expect(controller.state.mode, TravelMode.drive);
      expect(controller.state.route?.metres, 5081);
    },
  );
}
