import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:warang/features/directions/osrm_route_source.dart';
import 'package:warang/features/directions/polyline.dart';
import 'package:warang/features/directions/route_source.dart';
import 'package:warang/features/directions/straight_line.dart';

void main() {
  const kaliboCathedral = LatLng(11.7109, 122.3652);
  const kaliboAirport = LatLng(11.6794, 122.3762);

  test('decodePolyline6 decodes the Phase 1 Kalibo foot sample', () {
    final raw = File(
      'docs/evidence/FEAT-005/phase-1/kalibo_cathedral_to_airport_foot.json',
    ).readAsStringSync();
    final json = jsonDecode(raw) as Map<String, Object?>;
    final route =
        (json['routes']! as List<Object?>).first! as Map<String, Object?>;
    final points = decodePolyline6(route['geometry']! as String);

    expect(points.length, 111);
    expect(points.first.latitude, closeTo(11.710897, 1e-6));
    expect(points.first.longitude, closeTo(122.365207, 1e-6));
    expect(points.last.latitude, closeTo(11.679349, 1e-6));
    expect(points.last.longitude, closeTo(122.376243, 1e-6));
  });

  test('decodePolyline6 handles empty and truncated input safely', () {
    expect(decodePolyline6(''), isEmpty);
    expect(decodePolyline6('~'), isEmpty);
  });

  test('straightLine returns a two-point fallback with haversine metres', () {
    final result = straightLine(kaliboCathedral, kaliboAirport);
    expect(result.isStraightLine, isTrue);
    expect(result.seconds, isNull);
    expect(result.points, [kaliboCathedral, kaliboAirport]);
    expect(result.metres, closeTo(3700, 100));
  });

  group('OsrmRouteSource against local HttpServer', () {
    late HttpServer server;
    late String sampleFootJson;

    setUpAll(() {
      sampleFootJson = File(
        'docs/evidence/FEAT-005/phase-1/kalibo_cathedral_to_airport_foot.json',
      ).readAsStringSync();
    });

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    });

    tearDown(() async {
      await server.close(force: true);
    });

    Uri serverUri() => Uri.parse('http://127.0.0.1:${server.port}');

    test(
      'REQ-003 & REQ-006: URL, query, and headers for Walk and Drive',
      () async {
        final capturedUris = <Uri>[];
        final capturedHeaders = <Map<String, List<String>>>[];

        server.listen((req) async {
          capturedUris.add(req.uri);
          final headers = <String, List<String>>{};
          req.headers.forEach(
            (name, values) => headers[name] = List.of(values),
          );
          capturedHeaders.add(headers);
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(sampleFootJson);
          await req.response.close();
        });

        final source = OsrmRouteSource(
          baseUri: serverUri(),
          userAgent: 'Warang/1.0.0 (ph.warang.app)',
          minRequestGap: Duration.zero,
        );
        addTearDown(source.dispose);

        final walk = await source.route(
          from: kaliboCathedral,
          to: kaliboAirport,
          mode: TravelMode.walk,
        );
        final drive = await source.route(
          from: kaliboCathedral,
          to: kaliboAirport,
          mode: TravelMode.drive,
        );

        expect(walk.isStraightLine, isFalse);
        expect(walk.metres, closeTo(5008.2, 0.1));
        expect(walk.seconds, closeTo(4010.6, 0.1));
        expect(walk.points.length, 111);
        expect(drive.isStraightLine, isFalse);

        expect(
          capturedUris[0].path,
          '/routed-foot/route/v1/driving/122.3652,11.7109;122.3762,11.6794',
        );
        expect(
          capturedUris[1].path,
          '/routed-car/route/v1/driving/122.3652,11.7109;122.3762,11.6794',
        );
        for (final uri in capturedUris) {
          expect(uri.queryParameters, {
            'overview': 'full',
            'geometries': 'polyline6',
            'alternatives': 'false',
            'steps': 'false',
          });
        }
        for (final headers in capturedHeaders) {
          expect(headers['user-agent'], ['Warang/1.0.0 (ph.warang.app)']);
          // Only standard dart:io HTTP headers plus User-Agent.
          expect(
            headers.keys.toSet().difference({
              'user-agent',
              'accept-encoding',
              'host',
              'content-length',
            }),
            isEmpty,
          );
        }
      },
    );

    test('maps HTTP 400 NoRoute to RouteFailureReason.noRoute', () async {
      server.listen((req) async {
        req.response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.json
          ..write(
            '{"code":"NoRoute","message":"Impossible route between points"}',
          );
        await req.response.close();
      });

      final source = OsrmRouteSource(
        baseUri: serverUri(),
        minRequestGap: Duration.zero,
      );
      addTearDown(source.dispose);

      await expectLater(
        source.route(
          from: kaliboCathedral,
          to: kaliboAirport,
          mode: TravelMode.drive,
        ),
        throwsA(
          isA<RouteFailure>().having(
            (e) => e.reason,
            'reason',
            RouteFailureReason.noRoute,
          ),
        ),
      );
    });

    test('maps HTTP 429 to RouteFailureReason.rateLimited', () async {
      server.listen((req) async {
        req.response.statusCode = HttpStatus.tooManyRequests;
        await req.response.close();
      });

      final source = OsrmRouteSource(
        baseUri: serverUri(),
        minRequestGap: Duration.zero,
      );
      addTearDown(source.dispose);

      await expectLater(
        source.route(
          from: kaliboCathedral,
          to: kaliboAirport,
          mode: TravelMode.walk,
        ),
        throwsA(
          isA<RouteFailure>().having(
            (e) => e.reason,
            'reason',
            RouteFailureReason.rateLimited,
          ),
        ),
      );
    });

    test('maps HTTP 500 to RouteFailureReason.service', () async {
      server.listen((req) async {
        req.response.statusCode = HttpStatus.internalServerError;
        await req.response.close();
      });

      final source = OsrmRouteSource(
        baseUri: serverUri(),
        minRequestGap: Duration.zero,
      );
      addTearDown(source.dispose);

      await expectLater(
        source.route(
          from: kaliboCathedral,
          to: kaliboAirport,
          mode: TravelMode.walk,
        ),
        throwsA(
          isA<RouteFailure>().having(
            (e) => e.reason,
            'reason',
            RouteFailureReason.service,
          ),
        ),
      );
    });

    test('maps socket error to RouteFailureReason.offline', () async {
      final deadPort = server.port;
      await server.close(force: true);

      final source = OsrmRouteSource(
        baseUri: Uri.parse('http://127.0.0.1:$deadPort'),
        minRequestGap: Duration.zero,
      );
      addTearDown(source.dispose);

      await expectLater(
        source.route(
          from: kaliboCathedral,
          to: kaliboAirport,
          mode: TravelMode.walk,
        ),
        throwsA(
          isA<RouteFailure>().having(
            (e) => e.reason,
            'reason',
            RouteFailureReason.offline,
          ),
        ),
      );
    });

    test('maps slow response to RouteFailureReason.timeout', () async {
      final never = Completer<void>();
      addTearDown(() {
        if (!never.isCompleted) never.complete();
      });
      server.listen((req) async {
        await never.future;
        await req.response.close();
      });

      final source = OsrmRouteSource(
        baseUri: serverUri(),
        timeout: const Duration(milliseconds: 120),
        minRequestGap: Duration.zero,
      );
      addTearDown(source.dispose);

      await expectLater(
        source.route(
          from: kaliboCathedral,
          to: kaliboAirport,
          mode: TravelMode.walk,
        ),
        throwsA(
          isA<RouteFailure>().having(
            (e) => e.reason,
            'reason',
            RouteFailureReason.timeout,
          ),
        ),
      );
    });

    test('enforces minimum gap between consecutive requests', () async {
      final arrivals = <DateTime>[];
      server.listen((req) async {
        arrivals.add(DateTime.now());
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(sampleFootJson);
        await req.response.close();
      });

      final source = OsrmRouteSource(
        baseUri: serverUri(),
        minRequestGap: const Duration(milliseconds: 250),
      );
      addTearDown(source.dispose);

      await Future.wait([
        source.route(
          from: kaliboCathedral,
          to: kaliboAirport,
          mode: TravelMode.walk,
        ),
        source.route(
          from: kaliboCathedral,
          to: kaliboAirport,
          mode: TravelMode.drive,
        ),
      ]);

      expect(arrivals, hasLength(2));
      expect(
        arrivals[1].difference(arrivals[0]).inMilliseconds,
        greaterThanOrEqualTo(220),
      );
    });
  });
}
