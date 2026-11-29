import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:latlong2/latlong.dart';

import '../settings/about_screen.dart';
import 'polyline.dart';
import 'route_source.dart';

/// Online OSRM routing client for FOSSGIS `routing.openstreetmap.de` (D-1).
class OsrmRouteSource implements RouteSource {
  OsrmRouteSource({
    Uri? baseUri,
    String? userAgent,
    this.timeout = const Duration(seconds: 10),
    this.minRequestGap = const Duration(seconds: 1),
    HttpClient? httpClient,
    DateTime Function()? now,
  }) : _baseUri = baseUri ?? Uri.parse('https://routing.openstreetmap.de'),
       _userAgent =
           userAgent ?? 'Warang/${AboutScreen.version} (ph.warang.app)',
       _httpClient = httpClient ?? HttpClient(),
       _ownsClient = httpClient == null,
       _now = now ?? DateTime.now {
    _httpClient.connectionTimeout = timeout;
  }

  final Uri _baseUri;
  final String _userAgent;
  final Duration timeout;
  final Duration minRequestGap;
  final HttpClient _httpClient;
  final bool _ownsClient;
  final DateTime Function() _now;

  DateTime? _lastRequestAt;
  Future<void> _throttleChain = Future<void>.value();

  /// Builds the D-1 request URL carrying only coordinates, mode, and fixed
  /// route options.
  Uri buildUri({
    required LatLng from,
    required LatLng to,
    required TravelMode mode,
  }) {
    final profile = switch (mode) {
      TravelMode.walk => 'routed-foot',
      TravelMode.drive => 'routed-car',
    };
    final coords =
        '${from.longitude},${from.latitude};${to.longitude},${to.latitude}';
    return _baseUri.replace(
      path: '/$profile/route/v1/driving/$coords',
      queryParameters: const {
        'overview': 'full',
        'geometries': 'polyline6',
        'alternatives': 'false',
        'steps': 'false',
      },
    );
  }

  @override
  Future<RouteResult> route({
    required LatLng from,
    required LatLng to,
    required TravelMode mode,
  }) async {
    await _waitForThrottleSlot();
    final uri = buildUri(from: from, to: to, mode: mode);
    try {
      final request = await _httpClient.getUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final response = await request.close().timeout(timeout);
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);

      if (response.statusCode == HttpStatus.tooManyRequests) {
        throw const RouteFailure(RouteFailureReason.rateLimited, 'HTTP 429');
      }

      Map<String, Object?>? decoded;
      try {
        final raw = jsonDecode(body);
        if (raw is Map<String, Object?>) decoded = raw;
      } on FormatException {
        decoded = null;
      }

      if (decoded case {'code': 'NoRoute'}) {
        throw const RouteFailure(RouteFailureReason.noRoute);
      }

      if (response.statusCode != HttpStatus.ok) {
        throw RouteFailure(
          RouteFailureReason.service,
          'HTTP ${response.statusCode}',
        );
      }

      if (decoded case {
        'code': 'Ok',
        'routes': [
          {
            'distance': final num metres,
            'duration': final num seconds,
            'geometry': final String geometry,
          },
          ...,
        ],
      }) {
        final points = decodePolyline6(geometry);
        if (points.length < 2) {
          throw const RouteFailure(
            RouteFailureReason.service,
            'Empty route geometry',
          );
        }
        return RouteResult(
          points: points,
          metres: metres.toDouble(),
          seconds: seconds.toDouble(),
          isStraightLine: false,
        );
      }

      throw const RouteFailure(
        RouteFailureReason.service,
        'Unexpected OSRM response',
      );
    } on RouteFailure {
      rethrow;
    } on TimeoutException {
      throw const RouteFailure(RouteFailureReason.timeout);
    } on SocketException catch (e) {
      throw RouteFailure(RouteFailureReason.offline, e.message);
    } on HandshakeException catch (e) {
      throw RouteFailure(RouteFailureReason.offline, e.message);
    } on HttpException catch (e) {
      throw RouteFailure(RouteFailureReason.service, e.message);
    }
  }

  Future<void> _waitForThrottleSlot() {
    final slot = _throttleChain.then((_) async {
      final last = _lastRequestAt;
      if (last != null) {
        final elapsed = _now().difference(last);
        if (elapsed < minRequestGap) {
          await Future<void>.delayed(minRequestGap - elapsed);
        }
      }
      _lastRequestAt = _now();
    });
    _throttleChain = slot.catchError((_) {});
    return slot;
  }

  @override
  void dispose() {
    if (_ownsClient) {
      _httpClient.close(force: true);
    }
  }
}
