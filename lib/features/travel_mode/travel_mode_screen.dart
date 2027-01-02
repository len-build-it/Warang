import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/device_providers.dart';
import '../../app/shell/you_sheet.dart';
import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';
import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/place_categories.dart';
import '../../core/snap_crop.dart';
import '../../data/files/photo_store.dart';
import '../../data/places/place_book.dart';
import '../../data/places/place_book_installer.dart';
import '../../data/repository.dart';
import '../directions/directions_card.dart';
import '../directions/directions_controller.dart';
import '../directions/route_source.dart';
import '../map/warang_map.dart';
import '../maya/maya_companion.dart';
import '../places/place_picker_sheet.dart';
import 'moment_edit_sheet.dart';
import 'moment_polaroid.dart';

/// The map home (S2): the map, the avatar bubble, the recenter button, the
/// moment card (S4), and pin placement (S5). The dock lives in the shell.
class TravelModeScreen extends ConsumerStatefulWidget {
  const TravelModeScreen({super.key, this.onOpenYou});

  /// Opens the You sheet; null hides the avatar bubble.
  final VoidCallback? onOpenYou;

  @override
  ConsumerState<TravelModeScreen> createState() => TravelModeScreenState();
}

class TravelModeScreenState extends ConsumerState<TravelModeScreen> {
  final _mapKey = GlobalKey<WarangMapSurfaceState>();
  final _cardKey = GlobalKey();
  final _directionsCardKey = GlobalKey();
  final _moving = ValueNotifier<bool>(false);
  RouteResult? _lastFittedRoute;

  /// The selection and screen size the open card last made room for.
  ({MomentSelection selection, Size size})? _revealed;

  /// A just-saved moment whose pin lands on the map.
  String? _landingId;

  /// A place chosen from map search (FEAT-004 F1).
  BookPlace? _markedPlace;

  /// Directions state owned alongside [_markedPlace] (FEAT-005).
  late final DirectionsController _directions = DirectionsController(
    readLocation: () => ref.read(locationReaderProvider)(),
    readRouteSource: () => ref.read(routeSourceProvider),
  );

  /// Exposed for widget tests verifying directions state.
  @visibleForTesting
  DirectionsController get directionsController => _directions;

  /// A place chosen from placement search (FEAT-004 F2); cleared if the user
  /// pans away before confirming.
  BookPlace? _pendingPlacementPlace;

  /// OpenStreetMap's credit must be seen without a tap. It may fold into
  /// its button after five seconds.
  bool _creditOpen = true;

  /// The map opens with one short line; its button shows the licence too.
  bool _creditDetails = false;
  Timer? _creditTimer;

  @override
  void initState() {
    super.initState();
    _directions.addListener(_onDirectionsChanged);
    _creditTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _creditOpen = false);
    });
  }

  void _onDirectionsChanged() {
    if (!mounted) return;
    setState(() {});
    final route = _directions.state.route;
    if (route == null) {
      _lastFittedRoute = null;
      return;
    }
    if (!identical(route, _lastFittedRoute)) {
      _lastFittedRoute = route;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final topInset = MediaQuery.paddingOf(context).top;
        final topPad = math.max(topInset, 12.0) + 80.0;
        final below = WarangLayout.mapControlsClearance(context);
        final cardBox =
            _directionsCardKey.currentContext?.findRenderObject() as RenderBox?;
        final bottomPad = (cardBox?.size.height ?? 180.0) + below + 16.0;
        final map = _mapKey.currentState;
        if (map == null) return;
        // The place label sits above its point, below the search pill. Short
        // screens and large text keep at least 120 for the route itself.
        final free =
            MediaQuery.sizeOf(context).height - topPad - bottomPad - 120.0;
        final labelRoom = math.min(map.placeLabelHeight, math.max(0.0, free));
        map.fitRouteBounds(
          route.points,
          padding: EdgeInsets.fromLTRB(36, topPad + labelRoom, 36, bottomPad),
        );
      });
    }
  }

  void _toggleCredit() {
    _creditTimer?.cancel();
    setState(() {
      _creditOpen = !_creditOpen || !_creditDetails;
      _creditDetails = true;
    });
  }

  @override
  void dispose() {
    _creditTimer?.cancel();
    _directions.removeListener(_onDirectionsChanged);
    _directions.dispose();
    _moving.dispose();
    super.dispose();
  }

  /// Shows a just-saved [moment] landing on the map and confirms its trip,
  /// or cheers milestones and category stamps with the maya (M4, FEAT-004 F7)
  /// in order using `ScaffoldMessenger`'s queue.
  Future<void> showCaptured(Moment moment) async {
    setState(() => _landingId = moment.id);
    _focus(moment);
    final repository = ref.read(repositoryProvider);
    final trip = repository.trips.where((trip) => trip.id == moment.tripId);
    final saved = 'Saved to ${trip.isEmpty ? 'Everyday' : trip.first.title}';
    final milestones = await repository.claimMilestone(moment);
    if (!mounted) return;
    if (milestones.isEmpty) {
      showWarangSnackBar(context, saved);
      return;
    }
    for (var i = 0; i < milestones.length; i++) {
      final milestone = milestones[i];
      showWarangSnackBar(
        context,
        i == 0 ? '${milestone.message} $saved.' : milestone.message,
        replace: false,
        leading: const MayaCompanion(
          size: 48,
          place: MayaPlace.milestone,
          pose: MayaPose.cheer,
        ),
      );
    }
  }

  /// Focuses the map on moments at [placeId] (called from the stamp page).
  void focusPlace(String placeId) {
    final repository = ref.read(repositoryProvider);
    final matching = repository.moments
        .where(
          (m) =>
              m.placeId == placeId && m.latitude != null && m.longitude != null,
        )
        .toList();
    if (matching.isNotEmpty) {
      matching.sort((a, b) => b.capturedAt.compareTo(a.capturedAt));
      final target = matching.first;
      ref.read(selectedMomentProvider.notifier).select(target, focus: true);
      return;
    }
    final place = repository.placeById(placeId);
    if (place?.latitude != null && place?.longitude != null) {
      _mapKey.currentState?.moveToPlace(
        LatLng(place!.latitude!, place.longitude!),
        zoom: 16,
      );
    }
  }

  Future<void> _delete(Moment moment) async {
    final repository = ref.read(repositoryProvider);
    final selection = ref.read(selectedMomentProvider.notifier);
    WarangHaptic.medium.play();
    await repository.softDeleteMoment(moment.id);
    selection.clear();
    if (!mounted) return;
    showWarangSnackBar(
      context,
      'Moment deleted',
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          await repository.restoreMoment(moment.id);
          final restored = momentById(repository, moment.id);
          if (restored != null) selection.select(restored);
        },
      ),
    );
  }

  /// Moves the card to the moment captured just before (-1) or after (+1)
  /// this one, among the moments that have a pin.
  void _swipe(Moment current, int direction) {
    final pinned = momentsWithMapCoordinates(
      ref.read(repositoryProvider).moments,
    ).toList()..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
    final index = pinned.indexWhere((moment) => moment.id == current.id);
    final next = index + direction;
    if (index < 0 || next < 0 || next >= pinned.length) return;
    ref.read(selectedMomentProvider.notifier).select(pinned[next], focus: true);
  }

  void _clearMarkedPlaceAndDirections() {
    _directions.clear();
    if (_markedPlace != null) {
      setState(() => _markedPlace = null);
    }
  }

  void _startPlacement(Moment moment) {
    _directions.clear();
    setState(() {
      _markedPlace = null;
      _pendingPlacementPlace = null;
    });
    ref.read(selectedMomentProvider.notifier).clear();
    ref.read(placingMomentProvider.notifier).start(moment.id);
    _focus(moment);
  }

  void _endPlacement() {
    setState(() => _pendingPlacementPlace = null);
    final placing = ref.read(placingMomentProvider);
    final moment = placing == null
        ? null
        : momentById(ref.read(repositoryProvider), placing);
    ref.read(placingMomentProvider.notifier).stop();
    if (moment != null) {
      ref.read(selectedMomentProvider.notifier).select(moment);
    }
  }

  bool _saving = false;

  Future<void> _confirmPlacement() async {
    if (_saving) return;
    final id = ref.read(placingMomentProvider);
    final center = _mapKey.currentState?.center;
    if (id == null || center == null) return;
    setState(() => _saving = true);
    final repository = ref.read(repositoryProvider);
    final pendingPlace = _pendingPlacementPlace;
    try {
      await repository.placeMoment(
        id,
        center.latitude,
        center.longitude,
        place: pendingPlace,
      );
      if (mounted) _endPlacement();
    } on Exception catch (_) {
      if (mounted) {
        showWarangSnackBar(
          context,
          "Couldn't save this location. Try again.",
          aboveNavigation: false,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openMapPlaceSearch() async {
    final c = _mapKey.currentState?.center;
    final picked = await showPlacePickerSheet(
      context,
      near: c == null ? null : LatLng(c.latitude, c.longitude),
      allowUserPlace: false,
      showNearbyWhenEmpty: false,
    );
    if (!mounted || picked is! BookPlacePick) return;
    _directions.clear();
    setState(() => _markedPlace = picked.place);
    _mapKey.currentState?.moveToPlace(picked.place.latLng, zoom: 16);
  }

  Future<void> _searchDuringPlacement() async {
    final c = _mapKey.currentState?.center;
    final picked = await showPlacePickerSheet(
      context,
      near: c == null ? null : LatLng(c.latitude, c.longitude),
      allowUserPlace: false,
      showNearbyWhenEmpty: false,
    );
    if (!mounted || picked is! BookPlacePick) return;
    setState(() => _pendingPlacementPlace = picked.place);
    _mapKey.currentState?.moveToPlace(picked.place.latLng, zoom: 16);
  }

  void _focus(Moment moment) {
    if (moment.latitude == null || moment.longitude == null) return;
    _mapKey.currentState?.moveToCoordinate(moment.latitude!, moment.longitude!);
  }

  /// Once the card has a height, keeps the selected pin clear above it.
  void _revealPin(MomentSelection? selection, Moment? moment, Size size) {
    if (selection == null || moment == null) {
      _revealed = null;
      return;
    }
    final last = _revealed;
    if (last != null && last.selection == selection && last.size == size) {
      return;
    }
    _revealed = (selection: selection, size: size);
    final latitude = moment.latitude;
    final longitude = moment.longitude;
    if (latitude == null || longitude == null) return;
    // Only a new selection zooms; a resize keeps the zoom the user has.
    final zoom = selection.focus && last?.selection != selection;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final map = _mapKey.currentState;
      final mapBox = _mapKey.currentContext?.findRenderObject() as RenderBox?;
      final card = _cardKey.currentContext?.findRenderObject() as RenderBox?;
      if (map == null || mapBox == null || card == null) return;
      map.showPinBetween(
        LatLng(latitude, longitude),
        top: MediaQuery.paddingOf(context).top,
        bottom: mapBox.globalToLocal(card.localToGlobal(Offset.zero)).dy,
        zoom: zoom ? 15 : null,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(repositoryProvider);
    return AnimatedBuilder(
      animation: repository,
      builder: (context, _) => _content(context, repository),
    );
  }

  Widget _content(BuildContext context, WarangRepository repository) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final moments = repository.moments;
    final activeCategory = ref.watch(mapCategoryFilterProvider);
    final categoryCounts = <String, int>{};
    for (final moment in moments) {
      final key = moment.placeCategory;
      if (key != null && PlaceCategories.byKey(key) != null) {
        categoryCounts[key] = (categoryCounts[key] ?? 0) + 1;
      }
    }
    final filterCategories =
        categoryCounts.keys
            .map(PlaceCategories.byKey)
            .whereType<PlaceCategory>()
            .toList()
          ..sort((a, b) {
            final cmp = (categoryCounts[b.key] ?? 0).compareTo(
              categoryCounts[a.key] ?? 0,
            );
            if (cmp != 0) return cmp;
            return PlaceCategories.all
                .indexOf(a)
                .compareTo(PlaceCategories.all.indexOf(b));
          });
    final effectiveFilter =
        activeCategory != null && categoryCounts.containsKey(activeCategory)
        ? activeCategory
        : null;
    final visibleMoments = effectiveFilter == null
        ? moments
        : moments
              .where((moment) => moment.placeCategory == effectiveFilter)
              .toList(growable: false);
    final size = MediaQuery.sizeOf(context);
    final selection = ref.watch(selectedMomentProvider);
    final selected = selection == null
        ? null
        : momentById(repository, selection.momentId);
    final placingId = ref.watch(placingMomentProvider);
    final placing = placingId == null
        ? null
        : momentById(repository, placingId);
    final selectionNotifier = ref.read(selectedMomentProvider.notifier);
    final photoStore = ref.watch(photoStoreProvider);
    final navHeight = WarangLayout.navigationHeight(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final topOffset = math.max(topInset, 12.0) + 8.0;
    // The tallest card still leaves the selected pin room above it.
    final aboveCard = math.max(
      topOffset + 64,
      topInset + WarangPhotoPin.selectedSize + WarangPhotoPin.pointerRoom + 8,
    );
    _revealPin(selection, selected, size);
    final region = AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: selected == null
            ? (dark ? Brightness.light : Brightness.dark)
            : Brightness.light,
        statusBarBrightness: selected == null
            ? (dark ? Brightness.dark : Brightness.light)
            : Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        extendBody: true,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: WarangMapSurface(
                key: _mapKey,
                moments: visibleMoments,
                selectedId: selected?.id,
                placingId: placingId,
                tripRings: {
                  for (final trip in repository.trips)
                    if (WarangKeepsake.forTrip(trip) case final tone?)
                      trip.id: tone.fill,
                },
                palette: theme.extension<MapPalette>()!,
                dark: dark,
                tileStore: ref.watch(mapTileStoreProvider),
                photoStore: photoStore,
                onMomentTap: selectionNotifier.select,
                onMapTap:
                    selected != null ||
                        _markedPlace != null ||
                        _directions.state.isActive
                    ? () {
                        if (selected != null) selectionNotifier.clear();
                        _clearMarkedPlaceAndDirections();
                      }
                    : null,
                dimmed: selected != null,
                onDimmerTap: selectionNotifier.clear,
                landingId: _landingId,
                moving: _moving,
                markedPlace: _markedPlace,
                onClearMarkedPlace: _clearMarkedPlaceAndDirections,
                onDirections: _markedPlace == null
                    ? null
                    : () => unawaited(_directions.request(_markedPlace!)),
                route: _directions.state.route,
                markedPlaceAsPin: _directions.state.isActive,
                onUserPan: () {
                  if (_pendingPlacementPlace != null) {
                    setState(() => _pendingPlacementPlace = null);
                  }
                },
              ),
            ),
            // The dimmer already darkens the top under an open moment.
            if (selected == null)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: WarangTopScrim(),
              ),
            if (widget.onOpenYou != null && selected == null)
              Positioned(
                top: topOffset,
                left: 16,
                child: AvatarBubble(
                  repository: repository,
                  onPressed: widget.onOpenYou!,
                ),
              ),
            if (placingId == null && selected == null)
              Positioned(
                top: topOffset,
                left: 0,
                right: 0,
                // One column, so the filters clear the pill at any text size.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        left: widget.onOpenYou != null ? 76 : 16,
                        right: 16,
                      ),
                      child: _FindPlacePill(onPressed: _openMapPlaceSearch),
                    ),
                    if (filterCategories.length >= 2) ...[
                      const SizedBox(height: 8),
                      _CategoryFilterRow(
                        categories: filterCategories,
                        selectedKey: effectiveFilter,
                        onSelectAll: () => ref
                            .read(mapCategoryFilterProvider.notifier)
                            .clear(),
                        onToggle: (key) => ref
                            .read(mapCategoryFilterProvider.notifier)
                            .toggle(key),
                      ),
                    ],
                  ],
                ),
              ),
            if (placingId != null) ...[
              IgnorePointer(
                child: Center(
                  child: _PlacementPin(
                    ringColor: placing == null
                        ? null
                        : _tripTone(repository, placing.tripId)?.fill,
                    moment: placing,
                    photoStore: photoStore,
                    moving: _moving,
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _PlacementBar(
                  onCancel: _endPlacement,
                  onConfirm: _confirmPlacement,
                  onSearch: _searchDuringPlacement,
                ),
              ),
            ] else if (selected == null) ...[
              if (!_directions.state.isActive)
                Positioned(
                  left: 16,
                  right: 16,
                  // High enough to clear the map buttons and the capture
                  // button at any width.
                  bottom: navHeight + 54,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedSwitcher(
                        duration: WarangMotion.fade,
                        child: _creditOpen
                            ? _MapCredit(details: _creditDetails)
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(height: 12),
                      // A short screen, such as landscape, has room for one
                      // of them, so the hint waits for the credit to fold.
                      if (moments.isEmpty &&
                          (!_creditOpen || size.height >= 500))
                        const Center(
                          child: WarangSpeechBubble(
                            text: 'Tap the camera to drop your first pin',
                            persistent: true,
                          ),
                        ),
                    ],
                  ),
                ),
              if (_directions.state.isActive)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: WarangLayout.mapControlsClearance(context),
                  // A ticket, not a banner, on wide screens.
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: KeyedSubtree(
                        key: _directionsCardKey,
                        child: DirectionsCard(
                          state: _directions.state,
                          onModeChanged: (mode) =>
                              unawaited(_directions.switchMode(mode)),
                          onRetry: () => unawaited(_directions.retry()),
                          onOpenLocationSettings: () =>
                              unawaited(Geolocator.openLocationSettings()),
                          onClose: _directions.clear,
                        ),
                      ),
                    ),
                  ),
                ),
              // Each 48 touch target is 4 wider all round than its 40 disc,
              // which sits 16 from the edge and 16 above the dock.
              Positioned(
                left: 12,
                bottom: navHeight + 12,
                child: _MapButton(
                  glyph: WarangGlyphs.info,
                  glyphSize: 22,
                  tooltip: 'Map credits',
                  semanticLabel: 'OpenStreetMap credits and licence',
                  onPressed: _toggleCredit,
                ),
              ),
              Positioned(
                right: 12,
                bottom: navHeight + 12,
                child: _MapButton(
                  glyph: WarangGlyphs.recenter,
                  tooltip: 'Recenter',
                  semanticLabel: 'Recenter map on current location',
                  onPressed: () => _mapKey.currentState?.recenter(),
                ),
              ),
            ] else
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 560,
                      maxHeight: size.height - aboveCard,
                    ),
                    child: MomentCard(
                      key: _cardKey,
                      moment: selected,
                      repository: repository,
                      photoStore: photoStore,
                      onClose: selectionNotifier.clear,
                      onDelete: () => _delete(selected),
                      onPlaceOnMap: () => _startPlacement(selected),
                      onSwipe: (direction) => _swipe(selected, direction),
                      town:
                          selected.latitude == null ||
                              selected.longitude == null
                          ? null
                          : ref
                                .watch(
                                  townProvider((
                                    selected.latitude!,
                                    selected.longitude!,
                                  )),
                                )
                                .value,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    // Back leaves placement without changing the moment.
    return PopScope(
      canPop: placingId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && placingId != null) _endPlacement();
      },
      child: region,
    );
  }
}

/// The colour of the trip with [tripId], or null for Everyday.
KeepsakeTone? _tripTone(WarangRepository repository, String tripId) {
  for (final trip in repository.trips) {
    if (trip.id == tripId) return WarangKeepsake.forTrip(trip);
  }
  return null;
}

/// The live moment with [id], or null once it is deleted.
Moment? momentById(WarangRepository repository, String id) {
  for (final moment in repository.moments) {
    if (moment.id == id) return moment;
  }
  return null;
}

/// The S5 centre pin: the moment's own clay pin. It lifts 8 while the map
/// moves and drops back with `pop` when it rests. Its pointer marks the
/// exact centre of the map.
class _PlacementPin extends StatefulWidget {
  const _PlacementPin({
    required this.ringColor,
    required this.moment,
    required this.photoStore,
    required this.moving,
  });

  final Color? ringColor;
  final Moment? moment;
  final PhotoStore photoStore;
  final ValueListenable<bool> moving;

  @override
  State<_PlacementPin> createState() => _PlacementPinState();
}

class _PlacementPinState extends State<_PlacementPin> {
  late Future<File?> _file = _resolve();

  Future<File?> _resolve() async {
    final path = widget.moment?.thumbRelPath ?? widget.moment?.relPath;
    if (path == null) return null;
    final file = await widget.photoStore.resolve(path);
    return await file.exists() ? file : null;
  }

  @override
  void didUpdateWidget(covariant _PlacementPin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moment?.id != widget.moment?.id) _file = _resolve();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = WarangMotion.reduced(context);
    const height = WarangPhotoPin.size + WarangPhotoPin.pointerRoom;
    return Semantics(
      label: 'Pin at the centre of the map',
      child: ValueListenableBuilder<bool>(
        valueListenable: widget.moving,
        builder: (context, moving, child) => TweenAnimationBuilder<double>(
          tween: Tween(end: moving && !reduced ? -8 : 0),
          duration: moving
              ? WarangMotion.press
              : (reduced ? WarangMotion.fade : WarangMotion.pop.duration),
          curve: moving
              ? WarangMotion.pressCurve
              : (reduced ? Curves.linear : WarangMotion.pop.curve),
          builder: (context, lift, child) => Transform.translate(
            // The pointer's tip sits on the centre, so the pin rises half
            // its height above it.
            offset: Offset(0, -height / 2 + lift),
            child: child,
          ),
          child: child,
        ),
        child: FutureBuilder<File?>(
          future: _file,
          builder: (context, snapshot) => WarangPhotoPin(
            file: snapshot.data,
            ringColor: widget.ringColor,
            alignment: widget.moment == null
                ? Alignment.center
                : snapAlignment(
                    width: widget.moment!.width,
                    height: widget.moment!.height,
                    cropOffset: widget.moment!.cropOffset,
                  ),
          ),
        ),
      ),
    );
  }
}

class _PlacementBar extends StatelessWidget {
  const _PlacementBar({
    required this.onCancel,
    required this.onConfirm,
    required this.onSearch,
  });
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final search = ClayPressable(
      onPressed: onSearch,
      semanticLabel: 'Search for a place',
      tooltip: 'Search for a place',
      builder: (context, press) => ClaySurface(
        depth: ClayDepth.clay1,
        press: press,
        borderRadius: BorderRadius.circular(WarangRadius.control),
        child: const SizedBox(
          width: 56,
          height: 56,
          child: Center(child: WarangIcon(WarangGlyphs.search, size: 22)),
        ),
      ),
    );
    final cancel = WarangButton.secondary(
      besidePrimary: true,
      label: 'Cancel',
      onPressed: onCancel,
    );
    final confirm = WarangButton.primary(
      label: 'Confirm',
      onPressed: onConfirm,
    );
    return WarangSheetFrame(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Move the map to the spot',
                textAlign: TextAlign.center,
                style: WarangType.body.copyWith(
                  color: WarangNeutrals.of(context).inkSoft,
                ),
              ),
              const SizedBox(height: 14),
              if (MediaQuery.textScalerOf(context).scale(1) > 1.3) ...[
                // One below the other, so large text keeps whole words.
                Row(
                  children: [
                    search,
                    const SizedBox(width: 10),
                    Expanded(child: confirm),
                  ],
                ),
                const SizedBox(height: 10),
                cancel,
              ] else
                Row(
                  children: [
                    search,
                    const SizedBox(width: 10),
                    Expanded(child: cancel),
                    const SizedBox(width: 10),
                    Expanded(child: confirm),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Top map search pill (FEAT-004 F1): C5-style clay pill, 48 dp tall.
class _FindPlacePill extends StatelessWidget {
  const _FindPlacePill({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    return ClayPressable(
      onPressed: onPressed,
      semanticLabel: 'Find a place',
      builder: (context, press) => ExcludeSemantics(
        child: ClaySurface(
          depth: ClayDepth.clay2,
          press: press,
          borderRadius: BorderRadius.circular(WarangRadius.pill),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  WarangIcon(
                    WarangGlyphs.search,
                    size: 20,
                    color: neutrals.inkSoft,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Find a place',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: WarangType.body.copyWith(color: neutrals.inkFaint),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal row of category filter chips under the map search pill (FEAT-004 F5).
class _CategoryFilterRow extends StatelessWidget {
  const _CategoryFilterRow({
    required this.categories,
    required this.selectedKey,
    required this.onSelectAll,
    required this.onToggle,
  });

  final List<PlaceCategory> categories;
  final String? selectedKey;
  final VoidCallback onSelectAll;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            child: WarangChip(
              label: 'All',
              selected: selectedKey == null,
              onSelected: onSelectAll,
            ),
          ),
        ),
        for (final category in categories) ...[
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: WarangChip(
                label: category.name,
                tone: category.tone,
                icon: category.glyph,
                selected: selectedKey == category.key,
                onSelected: () => onToggle(category.key),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// A control on the map, as S2 draws recenter: a 40 `surface` clay circle
/// in a 48 touch target.
class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.glyph,
    required this.tooltip,
    required this.semanticLabel,
    required this.onPressed,
    this.glyphSize = 24,
  });
  final WarangGlyph glyph;
  final double glyphSize;
  final String tooltip;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ClayPressable(
    onPressed: onPressed,
    semanticLabel: semanticLabel,
    tooltip: tooltip,
    builder: (context, press) => SizedBox.square(
      dimension: 48,
      child: Center(
        child: ClaySurface(
          depth: ClayDepth.clay2,
          press: press,
          circle: true,
          child: SizedBox.square(
            dimension: 40,
            child: Center(child: WarangIcon(glyph, size: glyphSize)),
          ),
        ),
      ),
    ),
  );
}

/// The map's credit (T17.7), worded as the OpenStreetMap attribution
/// guideline asks. One short line names the source when the map opens; with
/// [details] it adds the licence and where to read it, printed rather than
/// linked, because the app has no way to open links.
class _MapCredit extends StatelessWidget {
  const _MapCredit({required this.details});

  final bool details;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ClaySurface(
      borderRadius: BorderRadius.circular(WarangRadius.chip),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(
        details
            ? 'Places and map © OpenStreetMap contributors\n'
                  'Open Database License, openstreetmap.org/copyright'
            : '© OpenStreetMap contributors',
        style: WarangType.caption.copyWith(
          color: WarangNeutrals.of(context).inkSoft,
          height: 1.15,
        ),
      ),
    ),
  );
}

/// S4 moment card: a C9 sheet over the dimmed map with the photo as a
/// polaroid, a place stamp on its corner, the date below, then Edit and
/// Delete. Swiping sideways moves between moments.
class MomentCard extends StatefulWidget {
  const MomentCard({
    super.key,
    required this.moment,
    required this.repository,
    required this.photoStore,
    required this.onClose,
    this.onDelete,
    this.onPlaceOnMap,
    this.onSwipe,
    this.town,
  });
  final Moment moment;
  final WarangRepository repository;
  final PhotoStore photoStore;
  final VoidCallback onClose;

  /// Deletes the moment; when null the card deletes it and closes.
  final VoidCallback? onDelete;

  /// Starts manual pin placement; when null the location actions are hidden.
  final VoidCallback? onPlaceOnMap;

  /// Asks for the previous (-1) or next (+1) moment.
  final ValueChanged<int>? onSwipe;

  /// The town for the photo's postmark, when it is known.
  final String? town;

  @override
  State<MomentCard> createState() => _MomentCardState();
}

class _MomentCardState extends State<MomentCard> {
  /// The direction of the last swipe: the outgoing polaroid leaves that way.
  int _direction = 1;

  Future<void> _edit() async {
    final outcome = await showMomentEditSheet(
      context,
      moment: widget.moment,
      repository: widget.repository,
    );
    if (!mounted) return;
    if (outcome == MomentEditOutcome.placeOnMap) {
      widget.onPlaceOnMap?.call();
      return;
    }
    if (outcome == MomentEditOutcome.saved) {
      final stamps = await widget.repository.claimCategoryStamps();
      if (!mounted) return;
      for (final stamp in stamps) {
        showWarangSnackBar(
          context,
          stamp.message,
          replace: false,
          leading: const MayaCompanion(
            size: 48,
            place: MayaPlace.milestone,
            pose: MayaPose.cheer,
          ),
        );
      }
    }
  }

  Future<void> _delete() async {
    final onDelete = widget.onDelete;
    if (onDelete != null) return onDelete();
    await widget.repository.softDeleteMoment(widget.moment.id);
    widget.onClose();
  }

  void _onSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 250 || widget.onSwipe == null) return;
    // A swipe to the left brings the next moment in from the right.
    final direction = velocity < 0 ? 1 : -1;
    setState(() => _direction = direction);
    widget.onSwipe!(direction);
  }

  @override
  Widget build(BuildContext context) {
    final moment = widget.moment;
    final neutrals = WarangNeutrals.of(context);
    final reduced = WarangMotion.reduced(context);
    return WarangSheetFrame(
      handle: Semantics(
        label: 'Close moment',
        button: true,
        onTap: widget.onClose,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onClose,
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) > 300) widget.onClose();
          },
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Close',
                  onPressed: widget.onClose,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const WarangIcon(WarangGlyphs.close, size: 18),
                ),
              ),
              GestureDetector(
                onHorizontalDragEnd: _onSwipe,
                child: AnimatedSwitcher(
                  duration: reduced
                      ? WarangMotion.fade
                      : WarangMotion.slide.duration,
                  switchInCurve: reduced
                      ? Curves.linear
                      : WarangMotion.slide.curve,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) {
                    if (reduced) {
                      return FadeTransition(opacity: animation, child: child);
                    }
                    final incoming = child.key == ValueKey(moment.id);
                    return AnimatedBuilder(
                      animation: animation,
                      child: child,
                      builder: (context, child) {
                        final away = 1 - animation.value;
                        final sign = incoming ? _direction : -_direction;
                        return FractionalTranslation(
                          translation: Offset(sign * away * 1.1, 0),
                          child: Transform.rotate(
                            angle: incoming
                                ? 0
                                : -_direction * away * 4 * math.pi / 180,
                            child: child,
                          ),
                        );
                      },
                    );
                  },
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, ?current],
                  ),
                  child: MomentPolaroid(
                    key: ValueKey(moment.id),
                    moment: moment,
                    photoStore: widget.photoStore,
                    onPlaceOnMap: widget.onPlaceOnMap,
                    town: widget.town,
                    tone: _tripTone(widget.repository, moment.tripId),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (moment.placeLabel != null &&
                  moment.placeLabel!.trim().isNotEmpty) ...[
                Row(
                  children: [
                    if (PlaceCategories.byKey(moment.placeCategory)
                        case final category?) ...[
                      CategoryDisc(category: category, size: 32),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            moment.placeLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: WarangType.titleS.copyWith(
                              color: neutrals.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatMomentTime(moment.capturedAt),
                            style: WarangType.meta.copyWith(
                              color: neutrals.inkFaint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ] else
                Text(
                  formatMomentTime(moment.capturedAt),
                  style: WarangType.meta.copyWith(color: neutrals.inkFaint),
                ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: WarangButton.secondary(
                      label: 'Edit',
                      icon: WarangGlyphs.edit,
                      onPressed: _edit,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: WarangButton.danger(
                      label: 'Delete',
                      icon: WarangGlyphs.delete,
                      onPressed: _delete,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
