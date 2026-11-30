import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide NavigationMode;
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide DistanceCalculator;
import '../../controllers/usac_campus_map_controller.dart';
import '../../core/offline/offline_tile_package.dart';
import '../../core/utils/distance_calculator.dart';
import '../../engine/search_engine.dart';
import '../../models/campus_building.dart';
import '../../models/campus_poi.dart';
import '../../models/campus_route.dart';
import '../../models/navigation_mode.dart';
import '../offline/campus_offline_tile_provider.dart';
import '../themes/usac_map_theme.dart';
import 'active_route_summary_card.dart';
import 'campus_category_bar.dart';
import 'campus_map_pin.dart';
import 'campus_place_card.dart';
import 'floor_selector.dart';
import 'poi_detail_sheet.dart';
import 'turn_by_turn_banner.dart';

typedef MapView = UsacCampusMap;

class UsacCampusMap extends StatefulWidget {
  final UsacCampusMapController? controller;
  final UsacMapTheme theme;
  final ValueChanged<CampusBuilding?>? onBuildingSelected;
  final ValueChanged<CampusRoute>? onRouteCalculated;
  final ValueChanged<CampusPoi>? onPoiTapped;
  final LatLng initialCenter;
  final double initialZoom;
  final List<CampusBuilding>? buildings;
  final CampusBuilding? routeDestination;
  final VoidCallback? onClearRoute;
  final ValueChanged<LatLng>? onUserLocationTap;
  final ValueChanged<LatLng>? onUserLocationChanged;
  final ValueChanged<String>? onAttributionTap;
  final VoidCallback? onArViewTap;
  final bool showControls;

  const UsacCampusMap({
    super.key,
    this.controller,
    this.theme = const UsacMapTheme(),
    this.onBuildingSelected,
    this.onRouteCalculated,
    this.onPoiTapped,
    this.initialCenter = const LatLng(14.5868, -90.5518),
    this.initialZoom = 16.5,
    this.buildings,
    this.routeDestination,
    this.onClearRoute,
    this.onUserLocationTap,
    this.onUserLocationChanged,
    this.onAttributionTap,
    this.onArViewTap,
    this.showControls = true,
  });

  @override
  State<UsacCampusMap> createState() => _UsacCampusMapState();
}

class _UsacCampusMapState extends State<UsacCampusMap> {
  static const LatLng _campusCenter = LatLng(14.5868, -90.5518);

  late UsacCampusMapController _controller;
  bool _internalController = false;
  bool _geolocationSupported = true;
  StreamSubscription<Position>? _positionSubscription;

  CampusCategoryItem? _activeCategory;
  bool _showParkingAndAccessLayer = false;
  bool _isSearchExpanded = false;
  Timer? _searchDebounce;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final GlobalKey _bottomPanelKey = GlobalKey();
  final GlobalKey _routeCardKey = GlobalKey();
  final CampusOfflineTileProvider _offlineTileProvider =
      CampusOfflineTileProvider(
    package: OfflineTilePackage.usacCampusDefault(),
  );
  double? _measuredBottomPanelHeight;
  double? _measuredRouteCardHeight;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
    } else {
      _controller = UsacCampusMapController();
      _internalController = true;
      _controller.loadData();
    }
    if (widget.theme.tileSources != null) {
      _controller.setTileSources(widget.theme.tileSources!, notify: false);
    }
    _controller.addListener(_onControllerChange);
    _startLocationTracking();

    if (widget.routeDestination != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _controller.selectBuilding(widget.routeDestination!.id);
      });
    }
  }

  @override
  void didUpdateWidget(covariant UsacCampusMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller &&
        widget.controller != null) {
      oldWidget.controller?.removeListener(_onControllerChange);
      _controller = widget.controller!;
      _controller.addListener(_onControllerChange);
    }

    if (widget.theme.tileSources != oldWidget.theme.tileSources &&
        widget.theme.tileSources != null) {
      _controller.setTileSources(widget.theme.tileSources!, notify: false);
    }

    if (widget.routeDestination != oldWidget.routeDestination &&
        widget.routeDestination != null) {
      _controller.selectBuilding(widget.routeDestination!.id);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _positionSubscription?.cancel();
    _controller.removeListener(_onControllerChange);
    _searchController.dispose();
    _searchFocusNode.dispose();
    if (_internalController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _scheduleBottomPanelMeasure({required bool isRouteActive}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final key = isRouteActive ? _routeCardKey : _bottomPanelKey;
      final renderBox = key.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox != null && renderBox.hasSize) {
        final nextHeight = renderBox.size.height;
        if (isRouteActive) {
          if (_measuredRouteCardHeight == null ||
              (_measuredRouteCardHeight! - nextHeight).abs() > 0.5) {
            setState(() => _measuredRouteCardHeight = nextHeight);
          }
        } else {
          if (_measuredBottomPanelHeight == null ||
              (_measuredBottomPanelHeight! - nextHeight).abs() > 0.5) {
            setState(() => _measuredBottomPanelHeight = nextHeight);
          }
        }
      }
    });
  }

  void _onControllerChange() {
    if (mounted) {
      setState(() {});
    }
  }

  // --- Cámara y Selección ---

  void _focusLocationAboveSheet(LatLng target, {double zoom = 17.4}) {
    try {
      // Desplaza ligeramente el centro hacia el sur para que el pin quede visible
      // en la mitad superior de la pantalla, arriba del panel inferior.
      final adjusted = LatLng(target.latitude - 0.00075, target.longitude);
      _controller.mapController.move(adjusted, zoom);
    } catch (_) {}
  }

  void _zoomBy(double delta) {
    try {
      final cam = _controller.mapController.camera;
      final nextZoom = (cam.zoom + delta).clamp(14.0, 20.0);
      _controller.mapController.move(cam.center, nextZoom);
    } catch (_) {}
  }

  void _selectCategory(CampusCategoryItem? category) {
    setState(() {
      _activeCategory = category;
      if (category != null && category.id == 'parking') {
        _showParkingAndAccessLayer = true;
      }
    });
  }

  void _clearSelectionAndFilters() {
    _searchDebounce?.cancel();
    setState(() {
      _activeCategory = null;
      _showParkingAndAccessLayer = false;
      _isSearchExpanded = false;
      _searchController.clear();
    });
    _controller.clearSearch();
    _controller.selectBuilding(null);
    widget.onBuildingSelected?.call(null);
  }

  void _handleMapTap(TapPosition tapPosition, LatLng point) {
    if (_isSearchExpanded) {
      setState(() => _isSearchExpanded = false);
      _searchFocusNode.unfocus();
    }

    final buildings = widget.buildings ?? _controller.buildings;
    CampusBuilding? tappedBuilding;

    for (final b in buildings) {
      if (b.polygon.isNotEmpty &&
          DistanceCalculator.isPointInPolygon(point, b.polygon)) {
        tappedBuilding = b;
        break;
      }
    }

    if (tappedBuilding == null) {
      for (final b in buildings) {
        if (DistanceCalculator.haversineDistance(point, b.center) <= 25.0) {
          tappedBuilding = b;
          break;
        }
      }
    }

    if (tappedBuilding != null) {
      _onBuildingTapped(tappedBuilding, openSheet: true);
    } else {
      _controller.selectBuilding(null);
      widget.onBuildingSelected?.call(null);
    }
  }

  void _onBuildingTapped(CampusBuilding building, {bool openSheet = true}) {
    _controller.selectBuilding(building.id);
    _focusLocationAboveSheet(building.center);
    widget.onBuildingSelected?.call(building);
    if (openSheet) {
      _showPlaceDetailSheet(building: building);
    }
  }

  void _onPoiTapped(
    CampusPoi poi, {
    CampusBuilding? parentBuilding,
    bool openSheet = true,
  }) {
    _controller.selectPoi(poi);
    final building =
        parentBuilding ?? _controller.repository.buildingsById[poi.buildingId];
    final targetLoc = poi.location ?? building?.center;
    if (targetLoc != null) {
      _focusLocationAboveSheet(targetLoc, zoom: 17.8);
    }
    widget.onPoiTapped?.call(poi);
    if (openSheet) {
      _showPlaceDetailSheet(building: building, poi: poi);
    }
  }

  void _showPlaceDetailSheet({CampusBuilding? building, CampusPoi? poi}) {
    PoiDetailSheet.show(
      context: context,
      building: building,
      poi: poi,
      currentFloor: _controller.selectedFloor,
      userLocation: _controller.userLocation,
      theme: widget.theme,
      communityRepository: _controller.communityRepository,
      hasCoveredPaths: _controller.hasCoveredPaths,
      onNavigate: (mode) async {
        if (mode == NavigationMode.covered && !_controller.hasCoveredPaths) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context)
            ..removeCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text(
                  'El mapa actual no cuenta con pasillos techados registrados.',
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
          return;
        }
        Navigator.of(context).pop();
        var userLoc = _controller.userLocation;
        if (userLoc == null) {
          await _updateCurrentPosition();
          userLoc = _controller.userLocation;
        }
        if (userLoc == null) return;
        final destId = poi?.id ?? building?.id;
        if (destId == null) return;
        final route = _controller.findRoute(
          origin: userLoc,
          destinationId: destId,
          mode: mode,
        );
        if (route != null) {
          widget.onRouteCalculated?.call(route);
        }
      },
    );
  }

  // --- Geolocalización ---

  Future<void> _startLocationTracking() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.linux) {
      _geolocationSupported = false;
      return;
    }
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!mounted || !serviceEnabled) return;

      var permission = await Geolocator.checkPermission();
      if (!mounted) return;
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (!mounted) return;
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      await _updateCurrentPosition();
      if (!mounted) return;

      await _positionSubscription?.cancel();
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
        ),
      ).listen(
        _onPositionReceived,
        onError: (_) {},
      );
    } on MissingPluginException {
      _geolocationSupported = false;
    } catch (_) {
      // Plataformas sin plugin de geolocalización o fallos de permisos no
      // deben bloquear el mapa.
    }
  }

  Future<void> _updateCurrentPosition() async {
    if (!_geolocationSupported) return;
    try {
      await _fetchCurrentPositionOnce().timeout(
        const Duration(seconds: 2),
        onTimeout: () {},
      );
    } on MissingPluginException {
      _geolocationSupported = false;
    } catch (_) {}
  }

  Future<void> _fetchCurrentPositionOnce() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!mounted || !serviceEnabled) return;
    final permission = await Geolocator.checkPermission();
    if (!mounted ||
        permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }
    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 2),
    );
    if (!mounted) return;
    _onPositionReceived(position);
  }

  void _onPositionReceived(Position position) {
    final userLoc = LatLng(position.latitude, position.longitude);
    final heading = position.heading.isFinite && position.heading >= 0.0
        ? position.heading
        : null;
    final speed =
        position.speed.isFinite && position.speed >= 0.0 ? position.speed : null;
    _controller.updateRealtimeUserPosition(
      userLoc,
      heading: heading,
      speed: speed,
    );
    widget.onUserLocationChanged?.call(userLoc);
  }

  Future<void> _handleLocationTap() async {
    if (_controller.userLocation == null) {
      await _updateCurrentPosition();
    }
    if (_controller.userLocation != null) {
      _focusLocationAboveSheet(_controller.userLocation!, zoom: 17.5);
    } else {
      try {
        _controller.mapController.move(_campusCenter, 16.5);
      } catch (_) {}
    }
  }

  // --- Datos filtrados para marcadores y carrusel ---

  List<CampusPlaceItem> _buildFilteredPlaces(List<CampusBuilding> buildings) {
    final userLoc = _controller.userLocation;
    final community = _controller.communityRepository;
    final items = <CampusPlaceItem>[];
    final addedIds = <String>{};

    bool matchesFilter(String category) {
      if (_activeCategory != null) {
        return _activeCategory!.matches(category);
      }
      if (_showParkingAndAccessLayer) {
        final c = category.toLowerCase();
        return c == 'parking' || c == 'garitas';
      }
      return true;
    }

    for (final b in buildings) {
      if (!matchesFilter(b.category)) continue;
      addedIds.add(b.id);
      items.add(
        CampusPlaceItem(
          id: b.id,
          name: b.name,
          code: b.code,
          category: b.category,
          location: b.center,
          building: b,
          distanceMeters: userLoc != null
              ? DistanceCalculator.haversineDistance(userLoc, b.center)
              : null,
          rating: community.getAggregate(b.id, category: b.category),
        ),
      );
    }

    // Incluir POIs con ubicación cuando hay una categoría activa o capa rápida
    if (_activeCategory != null || _showParkingAndAccessLayer) {
      for (final poi in _controller.repository.allPois) {
        if (addedIds.contains(poi.id)) continue;
        if (!matchesFilter(poi.category)) continue;
        final parent = _controller.repository.buildingsById[poi.buildingId];
        final loc = poi.location ?? parent?.center;
        if (loc == null) continue;
        addedIds.add(poi.id);
        items.add(
          CampusPlaceItem(
            id: poi.id,
            name: poi.name,
            code: poi.code,
            category: poi.category,
            location: loc,
            building: parent,
            poi: poi,
            distanceMeters: userLoc != null
                ? DistanceCalculator.haversineDistance(userLoc, loc)
                : null,
            rating: community.getAggregate(poi.id, category: poi.category),
          ),
        );
      }
    }

    if (userLoc != null) {
      items.sort(
        (a, b) => (a.distanceMeters ?? 0).compareTo(b.distanceMeters ?? 0),
      );
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveBuildings = widget.buildings ?? _controller.buildings;
    final selectedBuilding = _controller.selectedBuilding;
    final selectedPoi = _controller.selectedPoi;
    final currentRoute = _controller.currentRoute;
    final boundary = _controller.boundary;
    final filteredPlaces = _buildFilteredPlaces(effectiveBuildings);
    final hasSelectionOrFilter = _activeCategory != null ||
        _showParkingAndAccessLayer ||
        selectedBuilding != null ||
        selectedPoi != null;

    final isRouteActive = currentRoute != null || _controller.isNavigating;

    final mediaQuery = MediaQuery.of(context);
    final bottomSafePadding = mediaQuery.padding.bottom;
    final defaultExploreHeight =
        (filteredPlaces.isEmpty ? 196.0 : 290.0) + bottomSafePadding;
    final defaultRouteCardHeight = 132.0 + bottomSafePadding;
    final bottomObstacleHeight = isRouteActive
        ? (_measuredRouteCardHeight ?? defaultRouteCardHeight)
        : (widget.showControls
            ? (_measuredBottomPanelHeight ?? defaultExploreHeight)
            : bottomSafePadding);

    if (isRouteActive || widget.showControls) {
      _scheduleBottomPanelMeasure(isRouteActive: isRouteActive);
    }

    final activeLayer = widget.theme.offlineOnly
        ? CampusMapLayerType.offline
        : _controller.mapLayer;
    final activeLayerConfig = activeLayer == CampusMapLayerType.offline
        ? null
        : _controller.tileSources.configFor(activeLayer);
    final hasOnlineLayer = activeLayer != CampusMapLayerType.offline &&
        activeLayerConfig != null &&
        activeLayerConfig.urlTemplate.isNotEmpty;
    final overlayProvider = hasOnlineLayer && widget.theme.tileProvider == null
        ? _controller.diskOverlayTileProviderForLayer(activeLayer)
        : null;
    final attributionText = _controller.tileSources.attributionFor(activeLayer);
    final attributionUrl =
        _controller.tileSources.attributionUrlFor(activeLayer);
    final floorSelectorBottomOffset = attributionText.isNotEmpty ? 42.0 : 14.0;

    return Stack(
      children: [
        // 1. Mapa base
        FlutterMap(
          mapController: _controller.mapController,
          options: MapOptions(
            initialCenter: widget.initialCenter,
            initialZoom: widget.initialZoom,
            minZoom: 14.0,
            maxZoom: 20.0,
            onTap: _handleMapTap,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all,
            ),
          ),
          children: [
            if (!hasOnlineLayer)
              TileLayer(
                key: const ValueKey(CampusMapLayerType.offline),
                urlTemplate: widget.theme.tileUrlTemplate,
                userAgentPackageName: widget.theme.userAgentPackageName,
                tileProvider: widget.theme.tileProvider ?? _offlineTileProvider,
                maxZoom: 19,
              )
            else ...[
              TileLayer(
                key: ValueKey('${activeLayer.id}:${activeLayerConfig.urlTemplate}'),
                urlTemplate: activeLayerConfig.urlTemplate,
                subdomains: activeLayerConfig.subdomains,
                userAgentPackageName: activeLayerConfig.userAgentPackageName,
                maxNativeZoom: activeLayerConfig.maxNativeZoom,
                maxZoom: activeLayerConfig.maxZoom.toDouble(),
                tileProvider: widget.theme.tileProvider ??
                    _controller.diskTileProviderForLayer(activeLayer),
              ),
              if (overlayProvider != null &&
                  activeLayerConfig.overlayUrlTemplate != null)
                TileLayer(
                  key: ValueKey(
                    '${activeLayer.id}:overlay:${activeLayerConfig.overlayUrlTemplate}',
                  ),
                  urlTemplate: activeLayerConfig.overlayUrlTemplate!,
                  subdomains: activeLayerConfig.subdomains,
                  userAgentPackageName: activeLayerConfig.userAgentPackageName,
                  maxNativeZoom: activeLayerConfig.maxNativeZoom,
                  maxZoom: activeLayerConfig.maxZoom.toDouble(),
                  tileProvider: overlayProvider,
                ),
            ],
            if (boundary.isNotEmpty)
              PolygonLayer(
                polygons: [
                  Polygon(
                    points: boundary,
                    color: widget.theme.boundaryFillColor,
                    borderColor: widget.theme.boundaryBorderColor,
                    borderStrokeWidth: 2.0,
                  ),
                ],
              ),
            if (_controller.showBuildingPolygons)
              PolygonLayer(
                polygons: _buildBuildingPolygons(
                  effectiveBuildings,
                  selectedBuilding,
                  activeLayer,
                ),
              ),
            if (currentRoute != null)
              PolylineLayer(
                polylines: _buildRoutePolylines(currentRoute),
              ),
            MarkerLayer(
              markers: _buildMarkers(
                effectiveBuildings,
                filteredPlaces,
              ),
            ),
          ],
        ),

        // 2. Banner superior de navegación o barra superior de búsqueda
        if (currentRoute != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: TurnByTurnBanner(
              route: currentRoute,
              theme: widget.theme,
              trackingState: _controller.navigationTrackingState,
              onClose: () {
                _controller.clearRoute();
                widget.onClearRoute?.call();
              },
            ),
          )
        else if (widget.showControls)
          _buildTopFloatingBar(
            hasSelectionOrFilter: hasSelectionOrFilter,
          ),

        // Atribución legal visible sin traslapar controles ni paneles
        if (attributionText.isNotEmpty)
          Positioned(
            left: 12.0,
            bottom: bottomObstacleHeight + 6.0,
            child: SafeArea(
              top: false,
              bottom: false,
              child: _buildAttributionChip(attributionText, attributionUrl),
            ),
          ),

        // 4. Selector discreto de pisos interiores a la izquierda
        if (selectedBuilding != null && selectedBuilding.floorsCount > 1)
          Positioned(
            left: 12.0,
            bottom: bottomObstacleHeight + floorSelectorBottomOffset,
            child: SafeArea(
              top: false,
              bottom: false,
              child: FloorSelector(
                floorsCount: selectedBuilding.floorsCount,
                selectedFloor: _controller.selectedFloor,
                theme: widget.theme,
                onFloorSelected: (level) {
                  _controller.selectFloor(level);
                },
              ),
            ),
          ),

        // 5. Columna derecha de controles ergonómicos (zona del pulgar)
        if (widget.showControls)
          Positioned(
            right: 12.0,
            bottom: bottomObstacleHeight + 14.0,
            child: SafeArea(
              top: false,
              bottom: false,
              child: _buildRightControlsColumn(),
            ),
          ),

        // 6. Panel inferior unificado de exploración o ruta activa + selector de modo
        if (isRouteActive)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              key: _routeCardKey,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.showControls)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12.0, 0.0, 70.0, 10.0),
                    child: SafeArea(
                      top: false,
                      bottom: currentRoute == null,
                      child: _buildNavigationModeSelector(),
                    ),
                  ),
                if (currentRoute != null)
                  ActiveRouteSummaryCard(
                    route: currentRoute,
                    destinationName: selectedPoi?.name ??
                        selectedBuilding?.name ??
                        'Destino en Campus',
                    trackingState: _controller.navigationTrackingState,
                    theme: widget.theme,
                    onRecenter: _handleLocationTap,
                    onStopNavigation: () {
                      _controller.clearRoute();
                      widget.onClearRoute?.call();
                    },
                  ),
              ],
            ),
          )
        else if (widget.showControls)
          _buildExploreBottomPanel(filteredPlaces),
      ],
    );
  }

  void _onSearchQueryChanged(String value) {
    _searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      _controller.clearSearch();
      setState(() {});
      return;
    }
    setState(() {});
    _searchDebounce = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      _controller.search(value);
    });
  }

  // --- Controles superiores ---

  Widget _buildTopFloatingBar({
    required bool hasSelectionOrFilter,
  }) {
    final results = _isSearchExpanded && _searchController.text.trim().isNotEmpty
        ? _controller.searchResults
        : const <SearchResult>[];

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 10.0, 12.0, 0.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (_isSearchExpanded)
                    Expanded(child: _buildExpandedSearchField())
                  else ...[
                    _FloatingIconButton(
                      icon: Icons.search_rounded,
                      tooltip: 'Buscar en el campus',
                      theme: widget.theme,
                      onTap: () {
                        setState(() => _isSearchExpanded = true);
                        _searchFocusNode.requestFocus();
                      },
                    ),
                    const Spacer(),
                    if (hasSelectionOrFilter)
                      _FloatingIconButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Limpiar selección y filtros',
                        theme: widget.theme,
                        onTap: _clearSelectionAndFilters,
                      ),
                  ],
                ],
              ),
              if (_isSearchExpanded && results.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 8.0),
                  constraints: const BoxConstraints(maxHeight: 230.0),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18.0),
                    boxShadow: widget.theme.floatingShadow,
                  ),
                  child: Material(
                    color: widget.theme.surfaceColor,
                    borderRadius: BorderRadius.circular(18.0),
                    clipBehavior: Clip.antiAlias,
                    child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                    itemCount: results.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1.0,
                      color:
                          widget.theme.textPrimaryColor.withValues(alpha: 0.06),
                    ),
                    itemBuilder: (context, index) {
                      final r = results[index];
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          campusCategoryIcon(r.category),
                          color: widget.theme.primaryColor,
                        ),
                        title: Text(
                          r.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: widget.theme.cardTitleTextStyle,
                        ),
                        subtitle: Text(
                          r.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: widget.theme.subtitleTextStyle,
                        ),
                        onTap: () {
                          _searchDebounce?.cancel();
                          _controller.clearSearch();
                          setState(() {
                            _searchController.clear();
                            _isSearchExpanded = false;
                          });
                          _searchFocusNode.unfocus();
                          if (r.poi != null) {
                            _onPoiTapped(r.poi!, parentBuilding: r.building);
                          } else if (r.building != null) {
                            _onBuildingTapped(r.building!);
                          }
                        },
                      );
                    },
                  ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpandedSearchField() {
    return Container(
      height: 46.0,
      decoration: BoxDecoration(
        color: widget.theme.surfaceColor,
        borderRadius: BorderRadius.circular(widget.theme.controlBorderRadius),
        boxShadow: widget.theme.floatingShadow,
      ),
      child: Row(
        children: [
          const SizedBox(width: 12.0),
          Icon(
            Icons.search_rounded,
            size: 20.0,
            color: widget.theme.textSecondaryColor,
          ),
          const SizedBox(width: 8.0),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              textInputAction: TextInputAction.search,
              style: TextStyle(
                fontSize: 14.0,
                color: widget.theme.textPrimaryColor,
              ),
              onChanged: _onSearchQueryChanged,
              decoration: InputDecoration(
                hintText: 'Edificio, facultad, aula o servicio...',
                hintStyle: widget.theme.subtitleTextStyle.copyWith(
                  fontSize: 13.5,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.close_rounded,
              size: 20.0,
              color: widget.theme.textSecondaryColor,
            ),
            onPressed: () {
              _searchDebounce?.cancel();
              _controller.clearSearch();
              setState(() {
                _searchController.clear();
                _isSearchExpanded = false;
              });
              _searchFocusNode.unfocus();
            },
          ),
        ],
      ),
    );
  }

  // --- Selector de modos de transporte (solo en ruta activa) ---

  Widget _buildNavigationModeSelector() {
    final activeMode = _controller.navigationMode;
    final hasCovered = _controller.hasCoveredPaths;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 6.0),
        decoration: BoxDecoration(
          color: widget.theme.surfaceColor,
          borderRadius:
              BorderRadius.circular(widget.theme.controlBorderRadius),
          boxShadow: widget.theme.floatingShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _modeIconButton(
              mode: NavigationMode.pedestrian,
              icon: Icons.directions_walk_rounded,
              tooltip: 'A pie',
              isSelected: activeMode == NavigationMode.pedestrian,
            ),
            const SizedBox(width: 4.0),
            _modeIconButton(
              mode: NavigationMode.covered,
              icon: Icons.umbrella_rounded,
              tooltip: hasCovered
                  ? 'Ruta techada'
                  : 'Ruta techada (sin tramos techados en este mapa)',
              isSelected: activeMode == NavigationMode.covered,
              enabled: hasCovered,
            ),
            const SizedBox(width: 4.0),
            _modeIconButton(
              mode: NavigationMode.accessible,
              icon: Icons.accessible_rounded,
              tooltip: 'Ruta accesible',
              isSelected: activeMode == NavigationMode.accessible,
            ),
            const SizedBox(width: 4.0),
            _modeIconButton(
              mode: NavigationMode.vehicle,
              icon: Icons.directions_car_rounded,
              tooltip: 'En vehículo',
              isSelected: activeMode == NavigationMode.vehicle,
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeIconButton({
    required NavigationMode mode,
    required IconData icon,
    required String tooltip,
    required bool isSelected,
    bool enabled = true,
  }) {
    final iconColor = !enabled
        ? widget.theme.textSecondaryColor.withValues(alpha: 0.4)
        : (isSelected ? Colors.white : widget.theme.textPrimaryColor);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? () => _controller.setNavigationMode(mode) : null,
          borderRadius: BorderRadius.circular(10.0),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 38.0,
            height: 38.0,
            decoration: BoxDecoration(
              color: isSelected
                  ? widget.theme.chipActiveColor
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10.0),
            ),
            child: Icon(
              icon,
              size: 20.0,
              color: iconColor,
            ),
          ),
        ),
      ),
    );
  }

  // --- Columna derecha de controles ---

  Widget _buildRightControlsColumn() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _FloatingIconButton(
          icon: Icons.my_location_rounded,
          tooltip: 'Centrar en mi ubicación',
          theme: widget.theme,
          onTap: _handleLocationTap,
        ),
        const SizedBox(height: 10.0),
        _FloatingIconButton(
          icon: Icons.local_parking_rounded,
          tooltip: 'Ver parqueos y accesos',
          theme: widget.theme,
          isHighlighted: _showParkingAndAccessLayer,
          onTap: () {
            setState(() {
              _showParkingAndAccessLayer = !_showParkingAndAccessLayer;
              if (!_showParkingAndAccessLayer &&
                  _activeCategory?.id == 'parking') {
                _activeCategory = null;
              }
            });
          },
        ),
        const SizedBox(height: 10.0),
        _FloatingIconButton(
          icon: Icons.layers_rounded,
          tooltip: 'Capas del mapa y caché offline',
          theme: widget.theme,
          isHighlighted: _controller.mapLayer != CampusMapLayerType.hybrid ||
              !_controller.showBuildingPolygons,
          onTap: _showLayersAndCacheSheet,
        ),
        if (widget.onArViewTap != null) ...[
          const SizedBox(height: 10.0),
          _FloatingIconButton(
            icon: Icons.view_in_ar_rounded,
            tooltip: 'Vista AR',
            theme: widget.theme,
            onTap: widget.onArViewTap!,
          ),
        ],
        const SizedBox(height: 10.0),
        Container(
          decoration: BoxDecoration(
            color: widget.theme.surfaceColor,
            borderRadius:
                BorderRadius.circular(widget.theme.controlBorderRadius),
            boxShadow: widget.theme.floatingShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 46.0,
                height: 46.0,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.add_rounded,
                    size: 22.0,
                    color: widget.theme.textPrimaryColor,
                  ),
                  tooltip: 'Acercar mapa',
                  onPressed: () => _zoomBy(0.75),
                ),
              ),
              Container(
                width: 26.0,
                height: 1.0,
                color: widget.theme.textPrimaryColor.withValues(alpha: 0.08),
              ),
              SizedBox(
                width: 46.0,
                height: 46.0,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.remove_rounded,
                    size: 22.0,
                    color: widget.theme.textPrimaryColor,
                  ),
                  tooltip: 'Alejar mapa',
                  onPressed: () => _zoomBy(-0.75),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- Panel inferior unificado de exploración ---

  Widget _buildExploreBottomPanel(List<CampusPlaceItem> filteredPlaces) {
    final headerTitle = _activeCategory?.label ??
        (_showParkingAndAccessLayer ? 'Parqueos y Accesos' : 'Explorar Campus');

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        key: _bottomPanelKey,
        decoration: BoxDecoration(
          color: widget.theme.surfaceColor,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(widget.theme.sheetBorderRadius),
          ),
          boxShadow: widget.theme.floatingShadow,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Indicador de arrastre centrado
              Center(
                child: Container(
                  width: 38.0,
                  height: 4.0,
                  margin: const EdgeInsets.only(top: 10.0, bottom: 8.0),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2.0),
                  ),
                ),
              ),
              // Encabezado del panel
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              headerTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: widget.theme.titleTextStyle,
                            ),
                          ),
                          const SizedBox(width: 8.0),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8.0,
                              vertical: 2.0,
                            ),
                            decoration: BoxDecoration(
                              color: widget.theme.surfaceMutedColor,
                              borderRadius: BorderRadius.circular(10.0),
                            ),
                            child: Text(
                              '${filteredPlaces.length}',
                              style: TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w700,
                                color: widget.theme.textPrimaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44.0, 36.0),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      ),
                      onPressed: filteredPlaces.isEmpty
                          ? null
                          : () => _showAllPlacesModal(
                                headerTitle,
                                filteredPlaces,
                              ),
                      child: Text(
                        'Ver todos',
                        style: TextStyle(
                          fontSize: 13.0,
                          fontWeight: FontWeight.w700,
                          color: widget.theme.selectedPinColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8.0),
              // Carrusel horizontal de tarjetas
              if (filteredPlaces.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 16.0,
                  ),
                  child: Text(
                    'No hay lugares disponibles en esta categoría.',
                    style: widget.theme.subtitleTextStyle,
                  ),
                )
              else
                SizedBox(
                  height: 150.0,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    itemCount: filteredPlaces.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12.0),
                    itemBuilder: (context, index) {
                      final item = filteredPlaces[index];
                      final isSelected =
                          (_controller.selectedPoi?.id == item.id) ||
                              (_controller.selectedPoi == null &&
                                  _controller.selectedBuilding?.id == item.id);
                      return CampusPlaceCard(
                        item: item,
                        isSelected: isSelected,
                        theme: widget.theme,
                        onTap: () {
                          if (item.poi != null) {
                            _onPoiTapped(
                              item.poi!,
                              parentBuilding: item.building,
                            );
                          } else if (item.building != null) {
                            _onBuildingTapped(item.building!);
                          }
                        },
                      );
                    },
                  ),
                ),
              const SizedBox(height: 10.0),
              // Barra inferior unificada con chips de categoría
              CampusCategoryBar(
                selectedCategory: _activeCategory,
                theme: widget.theme,
                onCategorySelected: _selectCategory,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLayersAndCacheSheet() {
    _controller.refreshTileCacheSize();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: widget.theme.surfaceColor,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(widget.theme.sheetBorderRadius),
            ),
            boxShadow: widget.theme.floatingShadow,
          ),
          child: SafeArea(
            top: false,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final activeLayer = _controller.mapLayer;
                final isDownloading = _controller.isDownloadingCampusCache;
                final canPrecache = _controller.canPrecacheLayer(activeLayer);
                final progress = _controller.cacheDownloadProgress;
                final cacheMb = _controller.tileCacheSizeMb;

                return Padding(
                  padding: const EdgeInsets.fromLTRB(16.0, 10.0, 16.0, 16.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 38.0,
                          height: 4.0,
                          margin: const EdgeInsets.only(bottom: 10.0),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2.0),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Capas del mapa',
                              style: widget.theme.titleTextStyle,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8.0),
                      Row(
                        children: [
                          Expanded(
                            child: _LayerOptionTile(
                              label: 'Híbrido',
                              icon: Icons.layers_rounded,
                              isSelected:
                                  activeLayer == CampusMapLayerType.hybrid,
                              theme: widget.theme,
                              onTap: () => _controller
                                  .setMapLayer(CampusMapLayerType.hybrid),
                            ),
                          ),
                          const SizedBox(width: 8.0),
                          Expanded(
                            child: _LayerOptionTile(
                              label: 'Satélite',
                              icon: Icons.satellite_alt_rounded,
                              isSelected:
                                  activeLayer == CampusMapLayerType.satellite,
                              theme: widget.theme,
                              onTap: () => _controller
                                  .setMapLayer(CampusMapLayerType.satellite),
                            ),
                          ),
                          const SizedBox(width: 8.0),
                          Expanded(
                            child: _LayerOptionTile(
                              label: 'Calles',
                              icon: Icons.map_rounded,
                              isSelected:
                                  activeLayer == CampusMapLayerType.streets,
                              theme: widget.theme,
                              onTap: () => _controller
                                  .setMapLayer(CampusMapLayerType.streets),
                            ),
                          ),
                          const SizedBox(width: 8.0),
                          Expanded(
                            child: _LayerOptionTile(
                              label: 'Offline',
                              icon: Icons.offline_pin_rounded,
                              isSelected:
                                  activeLayer == CampusMapLayerType.offline,
                              theme: widget.theme,
                              onTap: () => _controller
                                  .setMapLayer(CampusMapLayerType.offline),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12.0),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          color: widget.theme.surfaceMutedColor,
                          borderRadius: BorderRadius.circular(14.0),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.pentagon_outlined,
                              size: 20.0,
                              color: widget.theme.primaryColor,
                            ),
                            const SizedBox(width: 10.0),
                            Expanded(
                              child: Text(
                                'Mostrar polígonos de referencia',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: widget.theme.textPrimaryColor,
                                ),
                              ),
                            ),
                            Switch.adaptive(
                              value: _controller.showBuildingPolygons,
                              activeThumbColor: widget.theme.primaryColor,
                              onChanged: (_) =>
                                  _controller.toggleBuildingPolygons(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12.0),
                      Container(
                        padding: const EdgeInsets.all(12.0),
                        decoration: BoxDecoration(
                          color: widget.theme.surfaceMutedColor,
                          borderRadius: BorderRadius.circular(14.0),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.download_for_offline_rounded,
                                  size: 20.0,
                                  color: widget.theme.primaryColor,
                                ),
                                const SizedBox(width: 8.0),
                                Expanded(
                                  child: Text(
                                    'Mapa sin conexión',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: widget.theme.textPrimaryColor,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8.0,
                                    vertical: 3.0,
                                  ),
                                  decoration: BoxDecoration(
                                    color: widget.theme.surfaceColor,
                                    borderRadius: BorderRadius.circular(8.0),
                                  ),
                                  child: Text(
                                    '${cacheMb.toStringAsFixed(2)} MB',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: widget.theme.textPrimaryColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (isDownloading) ...[
                              const SizedBox(height: 10.0),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4.0),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 6.0,
                                  backgroundColor: widget.theme.surfaceColor,
                                  color: widget.theme.selectedPinColor,
                                ),
                              ),
                              const SizedBox(height: 6.0),
                              Text(
                                'Descargando capa ${activeLayer.label}: ${(progress * 100).round()}%',
                                style: widget.theme.subtitleTextStyle,
                              ),
                            ],
                            if (!canPrecache &&
                                activeLayer != CampusMapLayerType.offline) ...[
                              const SizedBox(height: 8.0),
                              Text(
                                kIsWeb
                                    ? 'En navegador Web el caché persistente en disco no está disponible; el navegador administra la caché de teselas automáticamente.'
                                    : 'La fuente actual (${activeLayer.label}) no autoriza descarga masiva offline. Configura un proveedor autorizado o servidor propio para habilitarla.',
                                style: widget.theme.subtitleTextStyle.copyWith(
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10.0),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor:
                                          widget.theme.primaryColor,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 11.0,
                                        horizontal: 10.0,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12.0),
                                      ),
                                    ),
                                    onPressed: isDownloading || !canPrecache
                                        ? null
                                        : () => _controller
                                            .precacheUsacCampusLayer(),
                                    icon: const Icon(
                                      Icons.cloud_download_rounded,
                                      size: 18.0,
                                    ),
                                    label: const Text(
                                      'Guardar campus en caché',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8.0),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor:
                                        widget.theme.textPrimaryColor,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11.0,
                                      horizontal: 10.0,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12.0),
                                    ),
                                  ),
                                  onPressed: isDownloading ||
                                          _controller.tileCacheSizeBytes == 0
                                      ? null
                                      : () => _controller.clearTileCache(),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18.0,
                                  ),
                                  label: const Text(
                                    'Limpiar caché',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _showAllPlacesModal(String title, List<CampusPlaceItem> items) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (_, scrollCtrl) {
            return Container(
              decoration: BoxDecoration(
                color: widget.theme.surfaceColor,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(widget.theme.sheetBorderRadius),
                ),
              ),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      width: 38.0,
                      height: 4.0,
                      margin: const EdgeInsets.symmetric(vertical: 12.0),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2.0),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '$title (${items.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: widget.theme.titleTextStyle,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1.0),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollCtrl,
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const Divider(height: 1.0),
                      itemBuilder: (_, index) {
                        final item = items[index];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: widget.theme.surfaceMutedColor,
                            child: Icon(
                              campusCategoryIcon(item.category),
                              color: widget.theme.primaryColor,
                              size: 20.0,
                            ),
                          ),
                          title: Text(
                            item.name,
                            style: widget.theme.cardTitleTextStyle,
                          ),
                          subtitle: Text(
                            item.distanceMeters != null
                                ? '${item.distanceMeters!.round()} m'
                                : item.category.toUpperCase(),
                            style: widget.theme.subtitleTextStyle,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            if (item.poi != null) {
                              _onPoiTapped(
                                item.poi!,
                                parentBuilding: item.building,
                              );
                            } else if (item.building != null) {
                              _onBuildingTapped(item.building!);
                            }
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- Capas del mapa (Polilíneas, Marcadores, Polígonos) ---

  List<Polyline> _buildRoutePolylines(CampusRoute route) {
    if (route.edges.isEmpty) {
      return [
        Polyline(
          points: route.points,
          strokeWidth: widget.theme.routeWidth,
          color: widget.theme.routeStandardColor,
        ),
      ];
    }

    final polylines = <Polyline>[];
    for (int i = 0; i < route.edges.length && i + 1 < route.nodes.length; i++) {
      final edge = route.edges[i];
      final start = route.nodes[i].location;
      final end = route.nodes[i + 1].location;

      Color color;
      double width = widget.theme.routeWidth;
      if (edge.type == 'stairs') {
        color = widget.theme.routeStairsColor;
        width += 1.5;
      } else if (edge.type == 'covered') {
        color = widget.theme.routeCoveredColor;
      } else {
        color = widget.theme.routeStandardColor;
      }

      polylines.add(
        Polyline(
          points: [start, end],
          strokeWidth: width,
          color: color,
        ),
      );
    }

    return polylines;
  }

  List<Marker> _buildMarkers(
    List<CampusBuilding> buildings,
    List<CampusPlaceItem> filteredPlaces,
  ) {
    final markers = <Marker>[];

    // Marcador de ubicación del usuario
    if (_controller.userLocation != null) {
      markers.add(
        Marker(
          point: _controller.userLocation!,
          width: 36.0,
          height: 36.0,
          child: GestureDetector(
            onTap: () =>
                widget.onUserLocationTap?.call(_controller.userLocation!),
            child: Container(
              decoration: BoxDecoration(
                color: widget.theme.userLocationColor.withValues(alpha: 0.28),
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(4.0),
              child: Container(
                decoration: BoxDecoration(
                  color: widget.theme.userLocationColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.0),
                ),
                child: _controller.userHeading != null
                    ? Transform.rotate(
                        angle: _controller.userHeading! * pi / 180.0,
                        child: const Icon(
                          Icons.navigation,
                          color: Colors.white,
                          size: 14.0,
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
      );
    }

    // Pines por categoría / filtro activo
    if (_activeCategory != null || _showParkingAndAccessLayer) {
      for (final item in filteredPlaces) {
        final isSelected = (_controller.selectedPoi?.id == item.id) ||
            (_controller.selectedPoi == null &&
                _controller.selectedBuilding?.id == item.id);
        markers.add(
          Marker(
            point: item.location,
            width: 48.0,
            height: 54.0,
            alignment: Alignment.topCenter,
            child: CampusMapPin(
              icon: campusCategoryIcon(item.category),
              isSelected: isSelected,
              tooltip: item.name,
              theme: widget.theme,
              onTap: () {
                if (item.poi != null) {
                  _onPoiTapped(item.poi!, parentBuilding: item.building);
                } else if (item.building != null) {
                  _onBuildingTapped(item.building!);
                }
              },
            ),
          ),
        );
      }
    }

    // Entradas, POIs de piso y pin de edificio seleccionado
    final selected = _controller.selectedBuilding;
    if (selected != null) {
      if (_activeCategory == null &&
          !_showParkingAndAccessLayer &&
          _controller.selectedPoi == null) {
        markers.add(
          Marker(
            point: selected.center,
            width: 48.0,
            height: 54.0,
            alignment: Alignment.topCenter,
            child: CampusMapPin(
              icon: campusCategoryIcon(selected.category),
              isSelected: true,
              tooltip: selected.name,
              theme: widget.theme,
              onTap: () => _showPlaceDetailSheet(building: selected),
            ),
          ),
        );
      }

      for (final entrance in selected.entrances) {
        markers.add(
          Marker(
            point: entrance.location,
            width: 28.0,
            height: 28.0,
            child: Tooltip(
              message: entrance.name,
              child: Container(
                decoration: BoxDecoration(
                  color: widget.theme.primaryColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.0),
                ),
                child: const Icon(
                  Icons.meeting_room,
                  color: Colors.white,
                  size: 15.0,
                ),
              ),
            ),
          ),
        );
      }

      final currentFloorPois = selected.floors
          .where((f) => f.level == _controller.selectedFloor)
          .expand((f) => f.pois)
          .toList();

      for (int i = 0; i < currentFloorPois.length; i++) {
        final poi = currentFloorPois[i];
        final offsetLat = selected.center.latitude + (i - 1) * 0.00012;
        final offsetLng = selected.center.longitude + (i - 1) * 0.00012;
        final poiLoc = poi.location ?? LatLng(offsetLat, offsetLng);
        final isPoiSelected = _controller.selectedPoi?.id == poi.id;

        markers.add(
          Marker(
            point: poiLoc,
            width: 48.0,
            height: 54.0,
            alignment: Alignment.topCenter,
            child: CampusMapPin(
              icon: campusCategoryIcon(poi.category),
              isSelected: isPoiSelected,
              tooltip: poi.name,
              theme: widget.theme,
              onTap: () => _onPoiTapped(poi, parentBuilding: selected),
            ),
          ),
        );
      }
    }

    // Marcadores de origen y destino cuando hay ruta activa
    if (_controller.currentRoute != null &&
        _controller.currentRoute!.points.isNotEmpty) {
      final originPt = _controller.currentRoute!.points.first;
      final destPt = _controller.currentRoute!.points.last;

      markers.add(
        Marker(
          point: originPt,
          width: 30.0,
          height: 30.0,
          child: const Icon(Icons.trip_origin, color: Colors.green, size: 26.0),
        ),
      );

      markers.add(
        Marker(
          point: destPt,
          width: 34.0,
          height: 34.0,
          child: Icon(
            Icons.location_on,
            color: widget.theme.selectedPinColor,
            size: 32.0,
          ),
        ),
      );
    }

    return markers;
  }

  List<LatLng> _generateSquare(LatLng center, double radiusMeters) {
    const latToMeters = 111320.0;
    const lngToMeters = latToMeters * 0.967;
    final dLat = radiusMeters / latToMeters;
    final dLng = radiusMeters / lngToMeters;

    return [
      LatLng(center.latitude + dLat, center.longitude - dLng),
      LatLng(center.latitude + dLat, center.longitude + dLng),
      LatLng(center.latitude - dLat, center.longitude + dLng),
      LatLng(center.latitude - dLat, center.longitude - dLng),
      LatLng(center.latitude + dLat, center.longitude - dLng),
    ];
  }

  (Color, Color) _getPolygonColors(
    CampusBuilding b,
    bool isSelected,
    CampusMapLayerType activeLayer,
  ) {
    if (activeLayer.isSatelliteBased) {
      if (isSelected) {
        return (
          widget.theme.accentColor.withValues(alpha: 0.25),
          Colors.white,
        );
      }
      return (
        Colors.white.withValues(alpha: 0.20),
        Colors.white.withValues(alpha: 0.85),
      );
    }

    if (isSelected) {
      return (
        widget.theme.buildingSelectedColor,
        widget.theme.buildingSelectedBorderColor,
      );
    }
    switch (b.category.toLowerCase()) {
      case 'green_area':
      case 'garden':
      case 'park':
        return (const Color(0x354CAF50), const Color(0xFF2E7D32));
      case 'parking':
        return (const Color(0x30607D8B), const Color(0xFF546E7A));
      case 'sports':
        return (const Color(0x35FF9800), const Color(0xFFE65100));
      default:
        return (
          widget.theme.buildingDefaultColor,
          widget.theme.buildingBorderColor,
        );
    }
  }

  List<Polygon> _buildBuildingPolygons(
    List<CampusBuilding> buildings,
    CampusBuilding? selectedBuilding,
    CampusMapLayerType activeLayer,
  ) {
    final polygons = <Polygon>[];

    for (final b in buildings) {
      final isSelected = selectedBuilding?.id == b.id;
      final colors = _getPolygonColors(b, isSelected, activeLayer);
      final basePoints = b.polygon.isNotEmpty
          ? b.polygon
          : _generateSquare(b.center, 25.0);

      polygons.add(
        Polygon(
          points: basePoints,
          color: colors.$1,
          borderColor: colors.$2,
          borderStrokeWidth: isSelected
              ? (activeLayer.isSatelliteBased ? 2.5 : 3.0)
              : 1.5,
        ),
      );
    }

    return polygons;
  }

  Widget _buildAttributionChip(String attributionText, String? attributionUrl) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 190.0),
      child: Material(
        color: widget.theme.surfaceColor.withValues(alpha: 0.90),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10.0),
        ),
        elevation: 1.0,
        child: InkWell(
          borderRadius: BorderRadius.circular(10.0),
          onTap: () => _showAttributionDialog(attributionText, attributionUrl),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 12.0,
                  color: widget.theme.textSecondaryColor,
                ),
                const SizedBox(width: 4.0),
                Flexible(
                  child: Text(
                    attributionText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.0,
                      fontWeight: FontWeight.w500,
                      color: widget.theme.textSecondaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAttributionDialog(String attributionText, String? attributionUrl) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.theme.surfaceColor,
        title: const Text('Atribución del mapa'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(attributionText),
            if (attributionUrl != null && attributionUrl.isNotEmpty) ...[
              const SizedBox(height: 8.0),
              SelectableText(
                attributionUrl,
                style: TextStyle(
                  fontSize: 12.5,
                  color: widget.theme.selectedPinColor,
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (attributionUrl != null &&
              attributionUrl.isNotEmpty &&
              widget.onAttributionTap != null)
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                widget.onAttributionTap!(attributionUrl);
              },
              child: const Text('Abrir enlace'),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}

class _FloatingIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final UsacMapTheme theme;
  final bool isHighlighted;

  const _FloatingIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.theme,
    this.isHighlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isHighlighted ? theme.chipActiveColor : theme.surfaceColor;
    final fgColor = isHighlighted ? Colors.white : theme.textPrimaryColor;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(theme.controlBorderRadius),
          child: Container(
            width: 46.0,
            height: 46.0,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(theme.controlBorderRadius),
              boxShadow: theme.floatingShadow,
            ),
            child: Icon(icon, size: 21.0, color: fgColor),
          ),
        ),
      ),
    );
  }
}

class _LayerOptionTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final UsacMapTheme theme;
  final VoidCallback onTap;

  const _LayerOptionTile({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor =
        isSelected ? theme.primaryColor : theme.surfaceMutedColor;
    final fgColor = isSelected ? Colors.white : theme.textPrimaryColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.0),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 6.0),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(14.0),
            border: Border.all(
              color: isSelected
                  ? theme.primaryColor
                  : theme.textPrimaryColor.withValues(alpha: 0.08),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20.0, color: fgColor),
              const SizedBox(height: 4.0),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
