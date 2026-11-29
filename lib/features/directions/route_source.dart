import 'package:latlong2/latlong.dart';

/// Travel modes supported by FEAT-005 directions (D-6).
enum TravelMode { walk, drive }

/// A decoded route ready to draw on the map.
class RouteResult {
  const RouteResult({
    required this.points,
    required this.metres,
    required this.seconds,
    required this.isStraightLine,
  });

  final List<LatLng> points;
  final double metres;

  /// Estimated travel duration in seconds, or null for straight-line fallbacks.
  final double? seconds;
  final bool isStraightLine;
}

/// Typed failure reasons returned by a [RouteSource].
enum RouteFailureReason { offline, timeout, rateLimited, service, noRoute }

/// Thrown when a [RouteSource] cannot return a road route.
class RouteFailure implements Exception {
  const RouteFailure(this.reason, [this.detail]);

  final RouteFailureReason reason;
  final String? detail;

  @override
  String toString() => detail == null
      ? 'RouteFailure($reason)'
      : 'RouteFailure($reason: $detail)';
}

/// Fetches one road route between two points for a [TravelMode].
abstract interface class RouteSource {
  Future<RouteResult> route({
    required LatLng from,
    required LatLng to,
    required TravelMode mode,
  });

  void dispose();
}
