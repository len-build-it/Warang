import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../app/device_providers.dart';
import '../../data/places/place_book.dart';
import 'route_source.dart';
import 'straight_line.dart';

/// Straight-line threshold under which no route request is sent (FEAT-005).
const double alreadyHereMetres = 50.0;

enum DirectionsStatus {
  idle,
  locating,
  routing,
  road,
  fallback,
  noLocation,
  locationTimeout,
  alreadyHere,
}

/// Snapshot of the directions flow for the currently marked place.
class DirectionsState {
  const DirectionsState({
    this.status = DirectionsStatus.idle,
    this.mode = TravelMode.walk,
    this.place,
    this.origin,
    this.route,
    this.failureReason,
  });

  static const idle = DirectionsState();

  final DirectionsStatus status;
  final TravelMode mode;
  final BookPlace? place;
  final LatLng? origin;
  final RouteResult? route;
  final RouteFailureReason? failureReason;

  bool get isActive => status != DirectionsStatus.idle;
}

/// Owns the directions lifecycle for the travel map (FEAT-005).
///
/// Lives only in widget state for the open place marker; nothing is written
/// to Drift, the tile cache, or disk.
class DirectionsController extends ChangeNotifier {
  DirectionsController({
    required LocationReader readLocation,
    required RouteSource Function() readRouteSource,
  }) : _locationReader = readLocation,
       _routeSourceReader = readRouteSource;

  final LocationReader _locationReader;
  final RouteSource Function() _routeSourceReader;

  DirectionsState _state = DirectionsState.idle;
  int _generation = 0;

  DirectionsState get state => _state;

  /// Starts a directions request from the user's current location to [place].
  Future<void> request(BookPlace place, {TravelMode? mode}) async {
    final targetMode = mode ?? _state.mode;
    final gen = ++_generation;
    _setState(
      DirectionsState(
        status: DirectionsStatus.locating,
        mode: targetMode,
        place: place,
      ),
    );

    final LocationFix? fix;
    try {
      fix = await _locationReader();
    } on TimeoutException {
      if (gen != _generation) return;
      _setState(
        DirectionsState(
          status: DirectionsStatus.locationTimeout,
          mode: targetMode,
          place: place,
        ),
      );
      return;
    } on Exception {
      if (gen != _generation) return;
      _setState(
        DirectionsState(
          status: DirectionsStatus.noLocation,
          mode: targetMode,
          place: place,
        ),
      );
      return;
    }

    if (gen != _generation) return;
    if (fix == null) {
      _setState(
        DirectionsState(
          status: DirectionsStatus.noLocation,
          mode: targetMode,
          place: place,
        ),
      );
      return;
    }

    final origin = LatLng(fix.latitude, fix.longitude);
    await _fetchRoute(
      generation: gen,
      place: place,
      origin: origin,
      mode: targetMode,
    );
  }

  /// Switches between Walk and Drive using the already-read origin if present,
  /// or re-reading location if no origin is available yet.
  Future<void> switchMode(TravelMode mode) async {
    final place = _state.place;
    if (place == null) return;
    if (mode == _state.mode &&
        (_state.status == DirectionsStatus.road ||
            _state.status == DirectionsStatus.routing)) {
      return;
    }
    final origin = _state.origin;
    if (origin == null) {
      await request(place, mode: mode);
      return;
    }
    final gen = ++_generation;
    await _fetchRoute(
      generation: gen,
      place: place,
      origin: origin,
      mode: mode,
    );
  }

  /// Retries the current directions request for the active place and mode.
  Future<void> retry() async {
    final place = _state.place;
    if (place == null) return;
    await request(place, mode: _state.mode);
  }

  /// Cancels any in-flight result and returns to [DirectionsStatus.idle].
  void clear() {
    _generation++;
    if (_state.status == DirectionsStatus.idle) return;
    _setState(DirectionsState.idle);
  }

  Future<void> _fetchRoute({
    required int generation,
    required BookPlace place,
    required LatLng origin,
    required TravelMode mode,
  }) async {
    final fallback = straightLine(origin, place.latLng);
    if (fallback.metres < alreadyHereMetres) {
      if (generation != _generation) return;
      _setState(
        DirectionsState(
          status: DirectionsStatus.alreadyHere,
          mode: mode,
          place: place,
          origin: origin,
        ),
      );
      return;
    }

    _setState(
      DirectionsState(
        status: DirectionsStatus.routing,
        mode: mode,
        place: place,
        origin: origin,
        route: _state.route,
      ),
    );

    try {
      final result = await _routeSourceReader().route(
        from: origin,
        to: place.latLng,
        mode: mode,
      );
      if (generation != _generation) return;
      _setState(
        DirectionsState(
          status: DirectionsStatus.road,
          mode: mode,
          place: place,
          origin: origin,
          route: result,
        ),
      );
    } on RouteFailure catch (failure) {
      if (generation != _generation) return;
      _setState(
        DirectionsState(
          status: DirectionsStatus.fallback,
          mode: mode,
          place: place,
          origin: origin,
          route: fallback,
          failureReason: failure.reason,
        ),
      );
    } on Exception {
      if (generation != _generation) return;
      _setState(
        DirectionsState(
          status: DirectionsStatus.fallback,
          mode: mode,
          place: place,
          origin: origin,
          route: fallback,
          failureReason: RouteFailureReason.service,
        ),
      );
    }
  }

  void _setState(DirectionsState next) {
    _state = next;
    notifyListeners();
  }
}
