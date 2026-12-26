import 'package:latlong2/latlong.dart';

import 'route_source.dart';

const _distance = Distance();

/// Straight-line fallback between [start] and [end], using haversine metres.
RouteResult straightLine(LatLng start, LatLng end) => RouteResult(
  points: [start, end],
  metres: _distance.as(LengthUnit.Meter, start, end),
  seconds: null,
  isStraightLine: true,
);
