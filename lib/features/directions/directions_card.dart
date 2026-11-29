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

/// Clay summary card for FEAT-005 directions.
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

  static const sourceAttribution = 'Route online from OpenStreetMap (OSRM)';

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    final placeName = state.place?.name ?? 'Directions';

    return ClaySurface(
      depth: ClayDepth.clay2,
      borderRadius: BorderRadius.circular(WarangRadius.card),
      outline: BorderSide(color: neutrals.boundary),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  placeName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: WarangType.titleS.copyWith(color: neutrals.ink),
                ),
              ),
              IconButton(
                tooltip: 'Close directions',
                onPressed: onClose,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const WarangIcon(WarangGlyphs.close, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _body(context, neutrals),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, WarangNeutrals neutrals) {
    switch (state.status) {
      case DirectionsStatus.idle:
        return const SizedBox.shrink();
      case DirectionsStatus.locating:
      case DirectionsStatus.routing:
        return Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: neutrals.inkSoft,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Finding a route',
                style: WarangType.body.copyWith(color: neutrals.inkSoft),
              ),
            ),
          ],
        );
      case DirectionsStatus.noLocation:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Turn on location to get directions',
              style: WarangType.body.copyWith(color: neutrals.ink),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: WarangButton.quiet(
                label: 'Open location settings',
                expand: false,
                onPressed: onOpenLocationSettings,
              ),
            ),
          ],
        );
      case DirectionsStatus.locationTimeout:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Could not find where you are',
              style: WarangType.body.copyWith(color: neutrals.ink),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: WarangButton.quiet(
                label: 'Try again',
                expand: false,
                onPressed: onRetry,
              ),
            ),
          ],
        );
      case DirectionsStatus.alreadyHere:
        return Text(
          'You are already here',
          style: WarangType.body.copyWith(color: neutrals.ink),
        );
      case DirectionsStatus.road:
        final route = state.route!;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ModeToggle(mode: state.mode, onChanged: onModeChanged),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  formatRouteDistance(route.metres),
                  style: WarangType.titleS.copyWith(color: neutrals.ink),
                ),
                if (route.seconds case final seconds?)
                  Text(
                    formatRouteDuration(seconds),
                    style: WarangType.body.copyWith(color: neutrals.inkSoft),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              sourceAttribution,
              style: WarangType.meta.copyWith(color: neutrals.inkFaint),
            ),
          ],
        );
      case DirectionsStatus.fallback:
        final route = state.route!;
        final message = state.failureReason == RouteFailureReason.noRoute
            ? 'No road route found. Straight line shown.'
            : 'Straight line, not a road route';
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ModeToggle(mode: state.mode, onChanged: onModeChanged),
            const SizedBox(height: 10),
            Text(
              formatRouteDistance(route.metres),
              style: WarangType.titleS.copyWith(color: neutrals.ink),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              style: WarangType.body.copyWith(color: neutrals.inkSoft),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: WarangButton.quiet(
                label: 'Try again',
                expand: false,
                onPressed: onRetry,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              sourceAttribution,
              style: WarangType.meta.copyWith(color: neutrals.inkFaint),
            ),
          ],
        );
    }
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.onChanged});

  final TravelMode mode;
  final ValueChanged<TravelMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _ModeChip(
          label: 'Walk',
          selected: mode == TravelMode.walk,
          onTap: () => onChanged(TravelMode.walk),
        ),
        _ModeChip(
          label: 'Drive',
          selected: mode == TravelMode.drive,
          onTap: () => onChanged(TravelMode.drive),
        ),
      ],
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    final brightness = Theme.of(context).brightness;
    final fillColor = selected ? WarangKeepsake.amber.tint(brightness) : null;
    final textColor = selected
        ? WarangKeepsake.amber.text(brightness)
        : neutrals.inkSoft;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 72),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(WarangRadius.chip),
            child: ClaySurface(
              depth: selected ? ClayDepth.clay1 : ClayDepth.inset,
              color: fillColor,
              borderRadius: BorderRadius.circular(WarangRadius.chip),
              outline: BorderSide(
                color: selected ? WarangKeepsake.amber.fill : neutrals.boundary,
                width: selected ? 1.5 : 1,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: WarangType.titleS.copyWith(
                    color: textColor,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
