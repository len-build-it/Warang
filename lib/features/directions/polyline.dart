import 'package:latlong2/latlong.dart';

/// Decodes a Google-style encoded polyline with 1e6 precision (`polyline6`).
List<LatLng> decodePolyline6(String encoded) {
  final points = <LatLng>[];
  var index = 0;
  var lat = 0;
  var lon = 0;
  final length = encoded.length;

  while (index < length) {
    final dLat = _nextDelta(encoded, index);
    if (dLat == null) break;
    lat += dLat.delta;
    index = dLat.nextIndex;

    final dLon = _nextDelta(encoded, index);
    if (dLon == null) break;
    lon += dLon.delta;
    index = dLon.nextIndex;

    points.add(LatLng(lat / 1e6, lon / 1e6));
  }
  return points;
}

({int delta, int nextIndex})? _nextDelta(String encoded, int start) {
  var index = start;
  var shift = 0;
  var result = 0;
  final length = encoded.length;

  while (index < length) {
    final byte = encoded.codeUnitAt(index++) - 63;
    if (byte < 0) return null;
    result |= (byte & 0x1f) << shift;
    shift += 5;
    if (byte < 0x20) {
      final delta = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      return (delta: delta, nextIndex: index);
    }
  }
  return null;
}
