import 'package:flutter/material.dart';

import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';
import 'directions_controller.dart';
import 'route_source.dart';

/// Formats a route distance: metres under 1 km, one decimal km at/above 1 km.
String formatRouteDistance(double metres) {
  if (metres < 1000) return '${metres.round()} m';
  return '${(metres / 1000).toStringAsFixed(1)} km';
}

/// Formats an estimated travel duration: "about N min" or "about N h M min".
String formatRouteDuration(double seconds) {
  final totalMinutes = (seconds / 60).round().clamp(1, 100000);
  if (totalMinutes < 60) return 'about $totalMinutes min';
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (minutes == 0) return 'about $hours h';
  return 'about $hours h $minutes min';
}

/// The travel time as a big value and the word below it: "31" and "min", or
/// "1 h" and "20 min".
(String, String) routeTimeParts(double seconds) {
  final minutes = (seconds / 60).round().clamp(1, 100000);
  if (minutes < 60) return ('$minutes', 'min');
  final rest = minutes % 60;
  return ('${minutes ~/ 60} h', rest == 0 ? '' : '$rest min');
}

/// Summary card for FEAT-005 directions: a ticket to the place, with the
/// time and the distance on its stub.
///
/// The ticket is paper, which stays light in the dark theme, so everything
/// on it uses the light theme.
class DirectionsCard extends StatelessWidget {
  const DirectionsCard({
    super.key,
    required this.state,
    required this.onModeChanged,
    required this.onRetry,
    required this.onOpenLocationSettings,
    required this.onClose,
  });

  final DirectionsState state;
  final ValueChanged<TravelMode> onModeChanged;
  final VoidCallback onRetry;
  final VoidCallback onOpenLocationSettings;
  final VoidCallback onClose;

  static const sourceAttribution = 'Route © OpenStreetMap (OSRM)';

  static final _paperTheme = buildWarangTheme(Brightness.light);

  static const _stubWidth = 104.0;

  @override
  Widget build(BuildContext context) {
    // Beside a stub, large words would break in the middle. The ticket then
    // has no stub, and the time is a line of its own.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    final close = IconButton(
      tooltip: 'Close directions',
      onPressed: onClose,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: const WarangIcon(
        WarangGlyphs.close,
        size: 18,
        color: WarangPaper.ink,
      ),
    );
    return CustomPaint(
      painter: WarangTicketPainter(
        paper: WarangPaper.of(context),
        stripe: WarangKeepsake.amber.fill,
        stub: largeText ? 0 : _stubWidth,
        corner: 10,
        notch: 9,
        lifted: true,
      ),
      child: Theme(
        data: _paperTheme,
        child: largeText
            ? Padding(
                padding: const EdgeInsets.fromLTRB(26, 0, 0, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: _heading(maxLines: 3),
                          ),
                        ),
                        close,
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (state.route case final route?) ...[
                            const SizedBox(height: 4),
                            Text(
                              _summary(route),
                              style: WarangType.body.copyWith(
                                color: WarangPaper.ink,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          ..._body(),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(26, 14, 14, 14),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _heading(),
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: _body(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      width: _stubWidth,
                      child: Column(
                        children: [
                          Align(alignment: Alignment.centerRight, child: close),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 10, 14),
                              child: Center(child: _stub()),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _heading({int maxLines = 2}) {
    final place = state.place;
    final title = WarangType.titleS.copyWith(
      color: WarangPaper.ink,
      height: 1.2,
    );
    if (place == null) return Text('Directions', style: title);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('To', style: WarangType.meta.copyWith(color: WarangPaper.inkSoft)),
        Text(
          place.name,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: title,
        ),
      ],
    );
  }

  /// "about 31 min, 2.4 km", or the distance alone for a straight line.
  static String _summary(RouteResult route) {
    final distance = formatRouteDistance(route.metres);
    final seconds = route.seconds;
    return seconds == null
        ? distance
        : '${formatRouteDuration(seconds)}, $distance';
  }

  /// The stub: the time over the distance, a spinner, or a mark.
  Widget _stub() {
    final route = state.route;
    switch (state.status) {
      case DirectionsStatus.idle:
        return const SizedBox.shrink();
      case DirectionsStatus.locating:
      case DirectionsStatus.routing:
        return const SizedBox.square(
          dimension: 28,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: WarangPaper.ink,
          ),
        );
      case DirectionsStatus.noLocation:
      case DirectionsStatus.locationTimeout:
        return const WarangIcon(
          WarangGlyphs.pin,
          size: 32,
          color: WarangPaper.inkSoft,
        );
      case DirectionsStatus.alreadyHere:
        return const WarangIcon(
          WarangGlyphs.check,
          size: 32,
          color: WarangPaper.ink,
        );
      case DirectionsStatus.road:
      case DirectionsStatus.fallback:
        if (route == null) return const SizedBox.shrink();
        final distance = formatRouteDistance(route.metres);
        final seconds = route.seconds;
        final small = WarangType.meta.copyWith(
          color: WarangPaper.inkSoft,
          height: 1.25,
        );
        final big = WarangType.displayM.copyWith(
          color: WarangPaper.ink,
          fontSize: 40,
          height: 1,
        );
        if (seconds == null) {
          final gap = distance.lastIndexOf(' ');
          return _stubText(_summary(route), [
            Text(distance.substring(0, gap), style: big),
            Text(distance.substring(gap + 1), style: small),
          ]);
        }
        final (value, unit) = routeTimeParts(seconds);
        return _stubText(_summary(route), [
          Text('about', style: small),
          Text(value, style: big),
          if (unit.isNotEmpty)
            Text(unit, style: small.copyWith(color: WarangPaper.ink)),
          const SizedBox(height: 4),
          Text(distance, style: small),
        ]);
    }
  }

  Widget _stubText(String label, List<Widget> lines) => Semantics(
    label: label,
    excludeSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(mainAxisSize: MainAxisSize.min, children: lines),
    ),
  );

  List<Widget> _body() {
    final soft = WarangType.body.copyWith(color: WarangPaper.inkSoft);
    final ink = WarangType.body.copyWith(color: WarangPaper.ink);
    final retry = [
      const SizedBox(height: 10),
      WarangButton.quiet(label: 'Try again', expand: false, onPressed: onRetry),
    ];
    return switch (state.status) {
      DirectionsStatus.idle => const [],
      DirectionsStatus.locating ||
      DirectionsStatus.routing => [Text('Finding a route', style: soft)],
      DirectionsStatus.noLocation => [
        Text('Turn on location to get directions', style: ink),
        const SizedBox(height: 10),
        WarangButton.quiet(
          label: 'Location settings',
          expand: false,
          onPressed: onOpenLocationSettings,
        ),
      ],
      DirectionsStatus.locationTimeout => [
        Text('Could not find where you are', style: ink),
        ...retry,
      ],
      DirectionsStatus.alreadyHere => [
        Text('You are already here', style: ink),
      ],
      DirectionsStatus.road => [
        _modes(),
        const SizedBox(height: 6),
        Text(
          sourceAttribution,
          style: WarangType.caption.copyWith(color: WarangPaper.inkSoft),
        ),
      ],
      DirectionsStatus.fallback => [
        _modes(),
        const SizedBox(height: 6),
        Text(
          state.failureReason == RouteFailureReason.noRoute
              ? 'No road route found. Straight line shown.'
              : 'Straight line, not a road route',
          style: soft,
        ),
        ...retry,
      ],
    };
  }

  Widget _modes() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (mode, label) in const [
        (TravelMode.walk, 'Walk'),
        (TravelMode.drive, 'Drive'),
      ])
        WarangChip(
          label: label,
          tone: WarangKeepsake.amber,
          selected: state.mode == mode,
          onSelected: () => onModeChanged(mode),
        ),
    ],
  );
}
