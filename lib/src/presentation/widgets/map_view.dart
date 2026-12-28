import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide NavigationMode;
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide DistanceCalculator;

import '../../controllers/usac_campus_map_controller.dart';
import '../../core/algorithms/gps_kalman_filter.dart';
import '../../core/offline/offline_tile_package.dart';
import '../../core/utils/distance_calculator.dart';
import '../../engine/campus_community_repository.dart';
import '../../engine/campus_heading_fusion.dart';
import '../../engine/search_engine.dart';
import '../../models/campus_building.dart';
import '../../models/campus_incident.dart';
import '../../models/campus_poi.dart';
import '../../models/campus_route.dart';
import '../../models/campus_tile_config.dart';
import '../../models/navigation_mode.dart';
import '../offline/campus_offline_tile_provider.dart';
import '../themes/usac_map_theme.dart';
import '../vector/campus_vector_tile_layer.dart';
import 'active_route_summary_card.dart';
import 'campus_category_bar.dart';
import 'campus_place_card.dart';
import 'map/campus_explore_sheet.dart';
import 'map/campus_incident_sheet.dart';
import 'map/campus_layers_sheet.dart';
import 'map/campus_map_camera_animator.dart';
import 'map/campus_map_controls.dart';
import 'map/campus_map_features.dart';
import 'map/campus_map_layer_builder.dart';
import 'map/campus_origin_picker_sheet.dart';
import 'map/campus_responsive.dart';
import 'map/campus_search_overlay.dart';
import 'map/campus_settings_panel.dart';
import 'map/campus_side_panel.dart';
import 'poi_detail_sheet.dart';
import 'turn_by_turn_banner.dart';

typedef MapView = UsacCampusMap;

typedef DetailSheetFooterBuilder = Widget? Function(
  BuildContext context,
  CampusBuilding? building,
  CampusPoi? poi,
);

class UsacCampusMap extends StatefulWidget {
  final UsacCampusMapController? controller;
  final UsacMapTheme? theme;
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

  /// Controles granulares para embeber el mapa sin duplicar UI de la app anfitriona.
  final bool showSearchBar;
  final bool showCategoryChips;
  final bool showSidePanel;

  /// Si es `false` (por defecto, estilo Google Maps/Waze), el carrusel inferior
  /// en móvil permanece oculto hasta elegir una categoría para maximizar el mapa.
  final bool showExploreSheet;
  final bool showMapControls;
  final bool showSettingsButton;
  final bool showLayersButton;

  /// `null` muestra +/- solo en tablet/escritorio (en móvil se usa pellizco).
  final bool? showZoomControls;
  final bool useTopSafeArea;
  final bool initiallyExpandSidePanel;

  /// Capas adicionales de `flutter_map` (ej. pines patrocinados o alertas en vivo).
  final List<Widget> customMapLayers;

  /// Builder opcional para personalizar tarjetas en el carrusel de exploración.
  final CampusPlaceCardBuilder? placeCardBuilder;

  /// Builder opcional para añadir contenido promocional o acciones extra en
  /// la pestaña de detalles de `PoiDetailSheet`.
  final DetailSheetFooterBuilder? detailSheetFooterBuilder;

  /// Control de acceso opcional para funcionalidades monetizables (`CampusMapFeatures`).
  final bool Function(String featureId)? featureGate;

  /// Callback invocado cuando [featureGate] bloquea una funcionalidad.
  final ValueChanged<String>? onFeatureGateBlocked;

  /// Constructor opcional para renderizar opciones extra dentro de
  /// `Configuración` (ej. herramientas de prueba o preferencias de la app).
  final WidgetBuilder? settingsExtraBuilder;

  /// Callback opcional para alternar modo claro/oscuro desde un botón solo ícono.
  final VoidCallback? onToggleDarkMode;

  /// Controla si se muestra el botón de modo claro/oscuro dentro del mapa.
  /// Por defecto es `false` porque la app anfitriona suele manejar su propio tema.
  final bool showThemeToggle;

  const UsacCampusMap({
    super.key,
    this.controller,
    this.theme,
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
    this.showSearchBar = true,
    this.showCategoryChips = true,
    this.showSidePanel = true,
    this.showExploreSheet = false,
    this.showMapControls = true,
    this.showSettingsButton = true,
    this.showLayersButton = false,
    this.showZoomControls,
    this.useTopSafeArea = true,
    this.initiallyExpandSidePanel = false,
    this.customMapLayers = const [],
    this.placeCardBuilder,
    this.detailSheetFooterBuilder,
    this.featureGate,
    this.onFeatureGateBlocked,
    this.settingsExtraBuilder,
    this.onToggleDarkMode,
    this.showThemeToggle = false,
  });

  @override
  State<UsacCampusMap> createState() => _UsacCampusMapState();
}

class _UsacCampusMapState extends State<UsacCampusMap>
    with TickerProviderStateMixin {
  static const LatLng _campusCenter = LatLng(14.5868, -90.5518);

  late UsacCampusMapController _controller;
  late final CampusMapCameraAnimator _cameraAnimator;
  final GpsKalmanFilter _kalmanFilter = GpsKalmanFilter();
  final CampusHeadingFusion _headingFusion = CampusHeadingFusion();
  bool _internalController = false;
  bool _geolocationSupported = true;
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<CompassEvent>? _compassSubscription;

  CampusCategoryItem? _activeCategory;
  bool _showParkingAndAccessLayer = false;
  bool _isSearchExpanded = false;
  bool _isSidePanelOpen = true;
  bool _isSettingsOpen = false;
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
  late double _currentZoom;

  UsacMapTheme get _effectiveTheme =>
      widget.theme ?? UsacMapTheme.fromThemeData(Theme.of(context));

  // Caches de memoización para evitar recomputar listas pesadas en cada evento GPS
  List<CampusPlaceItem>? _cachedFilteredPlaces;
  List<CampusBuilding>? _cachedPlacesBuildingsRef;
  int _cachedPlacesBuildingsLength = -1;
  String? _cachedPlacesCategoryId;
  bool _cachedPlacesShowParking = false;
  LatLng? _cachedPlacesUserLoc;
  CampusCommunityRepository? _cachedPlacesCommunityRepo;

  List<Polygon>? _cachedBuildingPolygons;
  List<CampusBuilding>? _cachedPolyBuildingsRef;
  int _cachedPolyBuildingsLength = -1;
  String? _cachedPolySelectedBuildingId;
  CampusMapLayerType? _cachedPolyLayer;
  UsacMapTheme? _cachedPolyTheme;

  List<Polyline>? _cachedRoutePolylines;
  CampusRoute? _cachedPolylinesRouteRef;
  List<CampusRoute>? _cachedPolylinesAlternativesRef;
  UsacMapTheme? _cachedPolylinesTheme;

  List<Marker>? _cachedMarkers;
  UsacMapTheme? _cachedMarkersTheme;
  String? _cachedMarkersSelectedBuildingId;
  String? _cachedMarkersSelectedPoiId;
  int _cachedMarkersSelectedFloor = 1;
  CampusRoute? _cachedMarkersRouteRef;
  List<CampusPlaceItem>? _cachedMarkersPlacesRef;
  int _cachedMarkersPlacesLength = -1;
  bool _cachedMarkersShowFilterPins = false;
  int _cachedMarkersIncidentsSig = -1;
  int _cachedMarkersZoomBucket = -1;

  @override
  void initState() {
    super.initState();
    _currentZoom = widget.initialZoom;
    _isSidePanelOpen = widget.initiallyExpandSidePanel;
    if (widget.controller != null) {
      _controller = widget.controller!;
    } else {
      _controller = UsacCampusMapController();
      _internalController = true;
      _controller.loadData();
    }
    if (widget.theme?.tileSources != null) {
      _controller.setTileSources(widget.theme!.tileSources!, notify: false);
    }
    _cameraAnimator = CampusMapCameraAnimator(
      mapController: _controller.mapController,
      vsync: this,
    );
    _controller.addListener(_onControllerChange);
    _startLocationTracking();
    _startCompassTracking();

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
      _invalidateLayerCaches();
    }

    if (widget.theme?.tileSources != oldWidget.theme?.tileSources &&
        widget.theme?.tileSources != null) {
      _controller.setTileSources(widget.theme!.tileSources!, notify: false);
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
    _compassSubscription?.cancel();
    _cameraAnimator.dispose();
    _controller.removeListener(_onControllerChange);
    _searchController.dispose();
    _searchFocusNode.dispose();
    if (_internalController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _invalidateLayerCaches() {
    _cachedFilteredPlaces = null;
    _cachedBuildingPolygons = null;
    _cachedRoutePolylines = null;
    _cachedMarkers = null;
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

  bool _checkFeatureAccess(String featureId) {
    final gate = widget.featureGate;
    if (gate == null) return true;
    final allowed = gate(featureId);
    if (!allowed) {
      widget.onFeatureGateBlocked?.call(featureId);
    }
    return allowed;
  }

  String? _featureIdForMode(NavigationMode mode) {
    return switch (mode) {
      NavigationMode.vehicle => CampusMapFeatures.vehicleRouting,
      NavigationMode.covered => CampusMapFeatures.coveredRouting,
      NavigationMode.accessible => CampusMapFeatures.accessibleRouting,
      NavigationMode.pedestrian => null,
    };
  }

  // --- Cámara y Selección ---

  void _focusLocationAboveSheet(LatLng target, {double zoom = 17.4}) {
    final adjusted = LatLng(target.latitude - 0.00075, target.longitude);
    _cameraAnimator.animateTo(center: adjusted, zoom: zoom);
  }

  void _zoomBy(double delta) {
    try {
      final cam = _controller.mapController.camera;
      final nextZoom = (cam.zoom + delta).clamp(14.0, 20.0);
      _cameraAnimator.animateTo(center: cam.center, zoom: nextZoom);
    } catch (_) {}
  }

  void _handleCompassTap() {
    final nextFollow = !_controller.followUserHeading;
    _controller.setFollowUserHeading(nextFollow);
    if (!nextFollow) {
      try {
        final cam = _controller.mapController.camera;
        _cameraAnimator.animateTo(center: cam.center, rotation: 0.0);
      } catch (_) {}
    } else if (_controller.userHeading != null) {
      try {
        final cam = _controller.mapController.camera;
        _cameraAnimator.animateTo(
          center: cam.center,
          rotation: -_controller.userHeading!,
        );
      } catch (_) {}
    }
  }

  Future<void> _openReportIncidentSheet() async {
    if (!_checkFeatureAccess(CampusMapFeatures.incidentReporting)) {
      return;
    }
    LatLng targetLoc;
    if (_controller.userLocation != null) {
      targetLoc = _controller.userLocation!;
    } else {
      try {
        targetLoc = _controller.mapController.camera.center;
      } catch (_) {
        targetLoc = widget.initialCenter;
      }
    }

    await CampusIncidentReportSheet.show(
      context: context,
      targetLocation: targetLoc,
      theme: _effectiveTheme,
      onSubmit: (type, title, description) async {
        await _controller.reportIncident(
          type: type,
          location: targetLoc,
          title: title,
          description: description,
        );
      },
    );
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
    final tappedBuilding =
        CampusMapLayerBuilder.resolveTappedBuilding(buildings, point);

    if (tappedBuilding != null) {
      _onBuildingTapped(tappedBuilding, openSheet: true);
    } else {
      _controller.selectBuilding(null);
      widget.onBuildingSelected?.call(null);
    }
  }

  bool get _isWideViewport => MediaQuery.sizeOf(context).width >= 640.0;

  void _setParkingAndAccessLayer(bool show) {
    setState(() {
      _showParkingAndAccessLayer = show;
      if (!show && _activeCategory?.id == 'parking') {
        _activeCategory = null;
      }
    });
  }

  void _handleModeSelected(NavigationMode mode) {
    if (mode == NavigationMode.covered && !_controller.hasCoveredPaths) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Sin tramos techados'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    final featureId = _featureIdForMode(mode);
    if (featureId != null && !_checkFeatureAccess(featureId)) {
      return;
    }
    _controller.setNavigationMode(mode);
  }

  void _handleArTap() {
    if (widget.onArViewTap != null &&
        _checkFeatureAccess(CampusMapFeatures.arView)) {
      widget.onArViewTap!();
    }
  }

  void _handlePrecacheTap() {
    if (_checkFeatureAccess(CampusMapFeatures.offlinePrecache)) {
      _controller.precacheUsacCampusLayer();
    }
  }

  (String, String?) _resolveAttribution() {
    final activeLayer = _effectiveTheme.offlineOnly
        ? CampusMapLayerType.offline
        : _controller.mapLayer;
    final vectorConfig = _controller.tileSources.vectorConfig;
    final vectorAllowed =
        widget.featureGate?.call(CampusMapFeatures.vectorTiles) ?? true;
    final useVectorLayer = !kIsWeb &&
        activeLayer == CampusMapLayerType.streets &&
        vectorConfig != null &&
        _effectiveTheme.tileProvider == null &&
        vectorAllowed;
    return (
      _controller.tileSources.attributionFor(
        activeLayer,
        useVector: useVectorLayer,
      ),
      _controller.tileSources.attributionUrlFor(
        activeLayer,
        useVector: useVectorLayer,
      ),
    );
  }

  void _openLayersSheet() {
    _controller.refreshTileCacheSize();
    CampusLayersSheet.show(
      context: context,
      controller: _controller,
      theme: _effectiveTheme,
      onPrecacheTap: _handlePrecacheTap,
    );
  }

  void _openSettings(bool isWideLayout) {
    _controller.refreshTileCacheSize();
    if (isWideLayout) {
      setState(() => _isSettingsOpen = !_isSettingsOpen);
    } else {
      final (attributionText, attributionUrl) = _resolveAttribution();
      CampusSettingsPanel.show(
        context: context,
        controller: _controller,
        theme: _effectiveTheme,
        showParkingAndAccessLayer: _showParkingAndAccessLayer,
        onToggleParkingLayer: _setParkingAndAccessLayer,
        onReportIncidentTap: _openReportIncidentSheet,
        onArViewTap: widget.onArViewTap == null ? null : _handleArTap,
        onPrecacheTap: _handlePrecacheTap,
        settingsExtraBuilder: widget.settingsExtraBuilder,
        attributionText: attributionText,
        attributionUrl: attributionUrl,
        onAttributionTap: widget.onAttributionTap,
      );
    }
  }

  void _clearSearchQueryOnly() {
    _searchDebounce?.cancel();
    _controller.clearSearch();
    setState(() {
      _searchController.clear();
      _isSearchExpanded = false;
    });
    _searchFocusNode.unfocus();
  }

  void _onSearchResultSelected(SearchResult r) {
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
  }

  void _onBuildingTapped(CampusBuilding building, {bool openSheet = true}) {
    _controller.selectBuilding(building.id);
    widget.onBuildingSelected?.call(building);
    if (_isWideViewport) {
      _cameraAnimator.animateTo(center: building.center, zoom: 17.4);
      if (!_isSidePanelOpen) {
        setState(() => _isSidePanelOpen = true);
      }
      return;
    }
    _focusLocationAboveSheet(building.center);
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
    widget.onPoiTapped?.call(poi);
    if (_isWideViewport) {
      if (targetLoc != null) {
        _cameraAnimator.animateTo(center: targetLoc, zoom: 17.8);
      }
      if (!_isSidePanelOpen) {
        setState(() => _isSidePanelOpen = true);
      }
      return;
    }
    if (targetLoc != null) {
      _focusLocationAboveSheet(targetLoc, zoom: 17.8);
    }
    if (openSheet) {
      _showPlaceDetailSheet(building: building, poi: poi);
    }
  }

  void _onPlaceItemTapped(CampusPlaceItem item) {
    if (item.poi != null) {
      _onPoiTapped(item.poi!, parentBuilding: item.building);
    } else if (item.building != null) {
      _onBuildingTapped(item.building!);
    }
  }

  void _fitCameraToRoute(CampusRoute route) {
    if (route.points.length >= 2) {
      try {
        _controller.mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(route.points),
            padding: const EdgeInsets.fromLTRB(48.0, 120.0, 48.0, 200.0),
            maxZoom: 18.2,
          ),
        );
      } catch (_) {}
    } else if (route.points.length == 1) {
      _cameraAnimator.animateTo(center: route.points.first, zoom: 17.4);
    }
  }

  Future<void> _navigateToDestination({
    CampusBuilding? building,
    CampusPoi? poi,
    required NavigationMode mode,
    bool forceOriginPicker = false,
    bool popModal = true,
  }) async {
    if (mode == NavigationMode.covered && !_controller.hasCoveredPaths) {
      if (popModal) {
        Navigator.of(context).pop();
      }
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Sin tramos techados'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    final featureId = _featureIdForMode(mode);
    if (featureId != null && !_checkFeatureAccess(featureId)) {
      return;
    }
    if (popModal) {
      Navigator.of(context).pop();
    }
    final destId = poi?.id ?? building?.id;
    if (destId == null) return;

    var userLoc = _controller.userLocation;
    if (userLoc == null) {
      await _updateCurrentPosition();
      userLoc = _controller.userLocation;
    }

    CampusRoute? route;
    if (forceOriginPicker || userLoc == null) {
      if (!mounted) return;
      LatLng? mapCenter;
      try {
        mapCenter = _controller.mapController.camera.center;
      } catch (_) {}

      final pickedOrigin = await CampusOriginPickerSheet.show(
        context: context,
        buildings: widget.buildings ?? _controller.buildings,
        theme: _effectiveTheme,
        excludeBuildingId: building?.id,
        currentMapCenter: mapCenter,
        campusCenter: _campusCenter,
        destinationName: poi?.name ?? building?.name,
        hasGpsLocation: userLoc != null,
        userLocation: userLoc,
      );
      if (pickedOrigin == null || !mounted) return;

      if (pickedOrigin.building != null && poi == null && building != null) {
        route = _controller.startRouteBetweenBuildings(
          origin: pickedOrigin.building!,
          destination: building,
          mode: mode,
        );
      } else {
        route = _controller.findRoute(
          origin: pickedOrigin.location,
          destinationId: destId,
          mode: mode,
        );
      }
    } else {
      route = _controller.findRoute(
        origin: userLoc,
        destinationId: destId,
        mode: mode,
      );
    }

    if (!mounted) return;
    if (route != null) {
      widget.onRouteCalculated?.call(route);
      _fitCameraToRoute(route);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sin ruta disponible'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showPlaceDetailSheet({
    CampusBuilding? building,
    CampusPoi? poi,
  }) async {
    await PoiDetailSheet.show(
      context: context,
      building: building,
      poi: poi,
      currentFloor: _controller.selectedFloor,
      userLocation: _controller.userLocation,
      theme: _effectiveTheme,
      communityRepository: _controller.communityRepository,
      footer: widget.detailSheetFooterBuilder?.call(context, building, poi),
      hasCoveredPaths: _controller.hasCoveredPaths,
      onFloorSelected: _controller.selectFloor,
      onNavigate: (mode) => _navigateToDestination(
        building: building,
        poi: poi,
        mode: mode,
        forceOriginPicker: true,
        popModal: true,
      ),
      onNavigateWithCustomOrigin: (mode) => _navigateToDestination(
        building: building,
        poi: poi,
        mode: mode,
        forceOriginPicker: true,
        popModal: true,
      ),
    );
    // Refrescar ratings cacheados por si el usuario publicó una reseña
    if (mounted) {
      setState(() => _cachedFilteredPlaces = null);
    }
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

  void _startCompassTracking() {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    try {
      final stream = FlutterCompass.events;
      if (stream == null) return;
      _compassSubscription = stream.listen(
        (event) {
          if (!mounted) return;
          final fused = _headingFusion.updateFromCompass(event.heading);
          if (fused != null) {
            _controller.updateUserHeading(fused);
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      // Plataformas sin magnetómetro o tests sin plugin nativo.
    }
  }

  void _onPositionReceived(Position position) {
    final rawLoc = LatLng(position.latitude, position.longitude);
    final filtered = _kalmanFilter.process(
      location: rawLoc,
      accuracyMeters: position.accuracy > 0 ? position.accuracy : 10.0,
      timestamp: position.timestamp,
    );
    final userLoc = filtered?.location ?? rawLoc;
    final speed =
        position.speed.isFinite && position.speed >= 0.0 ? position.speed : null;
    final rawHeading = position.heading.isFinite && position.heading >= 0.0
        ? position.heading
        : null;
    final fusedHeading = _headingFusion.updateFromGps(
      gpsHeading: rawHeading,
      speedMps: speed,
    );
    _controller.updateRealtimeUserPosition(
      userLoc,
      heading: fusedHeading ?? rawHeading,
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
      _cameraAnimator.animateTo(center: _campusCenter, zoom: 16.5);
    }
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

  // --- Caches Memoizados ---

  List<CampusPlaceItem> _getFilteredPlaces(List<CampusBuilding> buildings) {
    final userLoc = _controller.userLocation;
    final community = _controller.communityRepository;
    final categoryId = _activeCategory?.id;

    final userMovedSignificantly = (_cachedPlacesUserLoc == null) !=
            (userLoc == null) ||
        (_cachedPlacesUserLoc != null &&
            userLoc != null &&
            DistanceCalculator.haversineDistance(
                  _cachedPlacesUserLoc!,
                  userLoc,
                ) >
                15.0);

    if (_cachedFilteredPlaces != null &&
        identical(_cachedPlacesBuildingsRef, buildings) &&
        _cachedPlacesBuildingsLength == buildings.length &&
        _cachedPlacesCategoryId == categoryId &&
        _cachedPlacesShowParking == _showParkingAndAccessLayer &&
        identical(_cachedPlacesCommunityRepo, community) &&
        !userMovedSignificantly) {
      return _cachedFilteredPlaces!;
    }

    final places = CampusMapLayerBuilder.buildFilteredPlaces(
      buildings: buildings,
      allPois: _controller.repository.allPois,
      buildingsById: _controller.repository.buildingsById,
      communityRepository: community,
      userLocation: userLoc,
      activeCategory: _activeCategory,
      showParkingAndAccessLayer: _showParkingAndAccessLayer,
    );

    _cachedFilteredPlaces = places;
    _cachedPlacesBuildingsRef = buildings;
    _cachedPlacesBuildingsLength = buildings.length;
    _cachedPlacesCategoryId = categoryId;
    _cachedPlacesShowParking = _showParkingAndAccessLayer;
    _cachedPlacesUserLoc = userLoc;
    _cachedPlacesCommunityRepo = community;

    return places;
  }

  List<Polygon> _getBuildingPolygons(
    List<CampusBuilding> buildings,
    CampusBuilding? selectedBuilding,
    CampusMapLayerType activeLayer,
  ) {
    if (_cachedBuildingPolygons != null &&
        identical(_cachedPolyBuildingsRef, buildings) &&
        _cachedPolyBuildingsLength == buildings.length &&
        _cachedPolySelectedBuildingId == selectedBuilding?.id &&
        _cachedPolyLayer == activeLayer &&
        _cachedPolyTheme == _effectiveTheme) {
      return _cachedBuildingPolygons!;
    }

    final polygons = CampusMapLayerBuilder.buildBuildingPolygons(
      buildings: buildings,
      selectedBuilding: selectedBuilding,
      activeLayer: activeLayer,
      theme: _effectiveTheme,
    );

    _cachedBuildingPolygons = polygons;
    _cachedPolyBuildingsRef = buildings;
    _cachedPolyBuildingsLength = buildings.length;
    _cachedPolySelectedBuildingId = selectedBuilding?.id;
    _cachedPolyLayer = activeLayer;
    _cachedPolyTheme = _effectiveTheme;

    return polygons;
  }

  List<Polyline> _getRoutePolylines(
    CampusRoute route,
    List<CampusRoute> alternativeRoutes,
  ) {
    if (_cachedRoutePolylines != null &&
        identical(_cachedPolylinesRouteRef, route) &&
        identical(_cachedPolylinesAlternativesRef, alternativeRoutes) &&
        _cachedPolylinesTheme == _effectiveTheme) {
      return _cachedRoutePolylines!;
    }

    final polylines = CampusMapLayerBuilder.buildRoutePolylines(
      route: route,
      alternativeRoutes: alternativeRoutes,
      theme: _effectiveTheme,
    );
    _cachedRoutePolylines = polylines;
    _cachedPolylinesRouteRef = route;
    _cachedPolylinesAlternativesRef = alternativeRoutes;
    _cachedPolylinesTheme = _effectiveTheme;
    return polylines;
  }

  int _incidentsSignature(List<CampusIncident> incidents) {
    if (incidents.isEmpty) return 0;
    return Object.hashAll(
      incidents.map(
        (i) => Object.hash(i.id, i.confirmationsCount, i.expiresAt),
      ),
    );
  }

  List<Marker> _getMarkers({
    required CampusBuilding? selectedBuilding,
    required CampusPoi? selectedPoi,
    required int selectedFloor,
    required CampusRoute? currentRoute,
    required List<CampusPlaceItem> filteredPlaces,
    required bool showFilterPins,
    required List<CampusIncident> incidents,
  }) {
    final incidentsSig = _incidentsSignature(incidents);
    final zoomBucket =
        _currentZoom >= 16.8 ? 100 : (_currentZoom * 2.0).round();
    if (_cachedMarkers != null &&
        _cachedMarkersTheme == _effectiveTheme &&
        _cachedMarkersSelectedBuildingId == selectedBuilding?.id &&
        _cachedMarkersSelectedPoiId == selectedPoi?.id &&
        _cachedMarkersSelectedFloor == selectedFloor &&
        identical(_cachedMarkersRouteRef, currentRoute) &&
        identical(_cachedMarkersPlacesRef, filteredPlaces) &&
        _cachedMarkersPlacesLength == filteredPlaces.length &&
        _cachedMarkersShowFilterPins == showFilterPins &&
        _cachedMarkersIncidentsSig == incidentsSig &&
        _cachedMarkersZoomBucket == zoomBucket) {
      return _cachedMarkers!;
    }

    final markers = <Marker>[
      ...CampusMapLayerBuilder.buildMarkers(
        theme: _effectiveTheme,
        userLocation: null,
        userHeading: null,
        selectedBuilding: selectedBuilding,
        selectedPoi: selectedPoi,
        selectedFloor: selectedFloor,
        currentRoute: currentRoute,
        filteredPlaces: filteredPlaces,
        showFilterPins: showFilterPins,
        mapZoom: _currentZoom,
        includeUserLocation: false,
        onClusterTap: (center) => _cameraAnimator.animateTo(
          center: center,
          zoom: (_currentZoom + 1.5).clamp(16.8, 19.0),
        ),
        onUserLocationTap: (loc) => widget.onUserLocationTap?.call(loc),
        onBuildingPinTap: (building) => _onBuildingTapped(building),
        onPoiPinTap: (poi, parent) =>
            _onPoiTapped(poi, parentBuilding: parent),
      ),
      ...CampusMapLayerBuilder.buildIncidentMarkers(
        incidents: incidents,
        theme: _effectiveTheme,
        onIncidentTap: (inc) => CampusIncidentDetailDialog.show(
          context: context,
          incident: inc,
          theme: _effectiveTheme,
          onConfirm: () => _controller.confirmIncident(inc.id),
        ),
      ),
    ];

    _cachedMarkers = markers;
    _cachedMarkersTheme = _effectiveTheme;
    _cachedMarkersSelectedBuildingId = selectedBuilding?.id;
    _cachedMarkersSelectedPoiId = selectedPoi?.id;
    _cachedMarkersSelectedFloor = selectedFloor;
    _cachedMarkersRouteRef = currentRoute;
    _cachedMarkersPlacesRef = filteredPlaces;
    _cachedMarkersPlacesLength = filteredPlaces.length;
    _cachedMarkersShowFilterPins = showFilterPins;
    _cachedMarkersIncidentsSig = incidentsSig;
    _cachedMarkersZoomBucket = zoomBucket;

    return markers;
  }

  Widget _buildRasterTileLayer(
    CampusMapLayerType layer,
    CampusTileLayerConfig config, {
    String keyPrefix = '',
  }) {
    return TileLayer(
      key: ValueKey('$keyPrefix${layer.id}:${config.urlTemplate}'),
      urlTemplate: config.urlTemplate,
      subdomains: config.subdomains,
      userAgentPackageName: config.userAgentPackageName,
      maxNativeZoom: config.maxNativeZoom,
      maxZoom: config.maxZoom.toDouble(),
      tileProvider: _effectiveTheme.tileProvider ??
          _controller.diskTileProviderForLayer(layer),
    );
  }

  Widget _buildMapCanvas({
    required List<CampusBuilding> effectiveBuildings,
    required CampusBuilding? selectedBuilding,
    required CampusPoi? selectedPoi,
    required CampusRoute? currentRoute,
    required List<LatLng> boundary,
    required List<CampusPlaceItem> filteredPlaces,
    required CampusMapLayerType activeLayer,
    required CampusTileLayerConfig? activeLayerConfig,
    required dynamic vectorConfig,
    required bool useVectorLayer,
    required bool hasOnlineLayer,
    required dynamic overlayProvider,
  }) {
    final userLocation = _controller.userLocation;
    final userHeading = _controller.userHeading;
    final selectedFloor = _controller.selectedFloor;
    final showFilterPins =
        _activeCategory != null || _showParkingAndAccessLayer;
    final activeIncidents = _controller.activeIncidents;
    final userLocationMarker = CampusMapLayerBuilder.buildUserLocationMarker(
      theme: _effectiveTheme,
      userLocation: userLocation,
      userHeading: userHeading,
      onUserLocationTap: (loc) => widget.onUserLocationTap?.call(loc),
    );

    return RepaintBoundary(
      child: FlutterMap(
        mapController: _controller.mapController,
        options: MapOptions(
          initialCenter: widget.initialCenter,
          initialZoom: widget.initialZoom,
          minZoom: 14.0,
          maxZoom: 20.0,
          backgroundColor: _effectiveTheme.surfaceMutedColor,
          onTap: _handleMapTap,
          onPositionChanged: (camera, _) {
            final nextZoom = camera.zoom;
            final crossedLod =
                (_currentZoom < 16.8) != (nextZoom < 16.8);
            if (crossedLod || (nextZoom - _currentZoom).abs() >= 0.35) {
              setState(() => _currentZoom = nextZoom);
            }
          },
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all,
          ),
        ),
        children: [
          if (useVectorLayer)
            CampusVectorTileLayer(
              config: vectorConfig,
              isDark: _effectiveTheme.isDark,
              fallbackBuilder: activeLayerConfig != null && hasOnlineLayer
                  ? (_) => _buildRasterTileLayer(
                        activeLayer,
                        activeLayerConfig,
                        keyPrefix: 'fallback:',
                      )
                  : null,
            )
          else if (!hasOnlineLayer)
            TileLayer(
              key: const ValueKey(CampusMapLayerType.offline),
              urlTemplate: _effectiveTheme.tileUrlTemplate,
              userAgentPackageName: _effectiveTheme.userAgentPackageName,
              tileProvider: _effectiveTheme.tileProvider ?? _offlineTileProvider,
              maxZoom: 19,
            )
          else ...[
            _buildRasterTileLayer(activeLayer, activeLayerConfig!),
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
              polygonLabels: false,
              polygons: [
                Polygon(
                  points: boundary,
                  color: _effectiveTheme.boundaryFillColor,
                  borderColor: _effectiveTheme.boundaryBorderColor,
                  borderStrokeWidth: 2.0,
                ),
              ],
            ),
          if (_controller.showBuildingPolygons)
            PolygonLayer(
              polygonLabels: false,
              simplificationTolerance: 0.4,
              polygons: _getBuildingPolygons(
                effectiveBuildings,
                selectedBuilding,
                activeLayer,
              ),
            ),
          if (currentRoute != null)
            PolylineLayer(
              polylines: _getRoutePolylines(
                currentRoute,
                const [],
              ),
            ),
          MarkerLayer(
            markers: _getMarkers(
              selectedBuilding: selectedBuilding,
              selectedPoi: selectedPoi,
              selectedFloor: selectedFloor,
              currentRoute: currentRoute,
              filteredPlaces: filteredPlaces,
              showFilterPins: showFilterPins,
              incidents: activeIncidents,
            ),
          ),
          if (userLocationMarker != null)
            MarkerLayer(
              markers: [userLocationMarker],
            ),
          ...widget.customMapLayers,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveBuildings = widget.buildings ?? _controller.buildings;
    final selectedBuilding = _controller.selectedBuilding;
    final selectedPoi = _controller.selectedPoi;
    final currentRoute = _controller.currentRoute;
    final boundary = _controller.boundary;
    final filteredPlaces = _getFilteredPlaces(effectiveBuildings);
    final hasSelectionOrFilter = _activeCategory != null ||
        _showParkingAndAccessLayer ||
        selectedBuilding != null ||
        selectedPoi != null;
    final isRouteActive = currentRoute != null || _controller.isNavigating;

    final mediaQuery = MediaQuery.of(context);
    final bottomSafePadding = mediaQuery.padding.bottom;
    final isWideLayout =
        campusViewportForWidth(mediaQuery.size.width) !=
            CampusViewportClass.mobile;

    final showExplorePanel = !isRouteActive &&
        widget.showControls &&
        (widget.showExploreSheet ||
            _activeCategory != null ||
            _showParkingAndAccessLayer);
    final defaultExploreHeight =
        (filteredPlaces.isEmpty ? 120.0 : 164.0) + bottomSafePadding;
    final defaultRouteCardHeight = 128.0 + bottomSafePadding;
    final bottomObstacleHeight = isRouteActive
        ? (_measuredRouteCardHeight ?? defaultRouteCardHeight)
        : (showExplorePanel
            ? (_measuredBottomPanelHeight ?? defaultExploreHeight)
            : bottomSafePadding);

    if (!isWideLayout && (isRouteActive || showExplorePanel)) {
      _scheduleBottomPanelMeasure(isRouteActive: isRouteActive);
    }

    final activeLayer = _effectiveTheme.offlineOnly
        ? CampusMapLayerType.offline
        : _controller.mapLayer;
    final activeLayerConfig = activeLayer == CampusMapLayerType.offline
        ? null
        : _controller.tileSources.configFor(activeLayer);
    final vectorConfig = _controller.tileSources.vectorConfig;
    final vectorAllowed =
        widget.featureGate?.call(CampusMapFeatures.vectorTiles) ?? true;
    final useVectorLayer = !kIsWeb &&
        activeLayer == CampusMapLayerType.streets &&
        vectorConfig != null &&
        _effectiveTheme.tileProvider == null &&
        vectorAllowed;
    final hasOnlineLayer = activeLayer != CampusMapLayerType.offline &&
        activeLayerConfig != null &&
        activeLayerConfig.urlTemplate.isNotEmpty;
    final overlayProvider = hasOnlineLayer && _effectiveTheme.tileProvider == null
        ? _controller.diskOverlayTileProviderForLayer(activeLayer)
        : null;
    final attributionText = _controller.tileSources.attributionFor(
      activeLayer,
      useVector: useVectorLayer,
    );
    final attributionUrl = _controller.tileSources.attributionUrlFor(
      activeLayer,
      useVector: useVectorLayer,
    );
    final searchResults = _searchController.text.trim().isNotEmpty
        ? _controller.searchResults
        : const <SearchResult>[];

    double currentMapRotation = 0.0;
    try {
      currentMapRotation = _controller.mapController.camera.rotation;
    } catch (_) {}

    final exploreHeaderTitle = _activeCategory?.label ??
        (_showParkingAndAccessLayer ? 'Parqueos' : 'Explorar');

    final mapCanvas = _buildMapCanvas(
      effectiveBuildings: effectiveBuildings,
      selectedBuilding: selectedBuilding,
      selectedPoi: selectedPoi,
      currentRoute: currentRoute,
      boundary: boundary,
      filteredPlaces: filteredPlaces,
      activeLayer: activeLayer,
      activeLayerConfig: activeLayerConfig,
      vectorConfig: vectorConfig,
      useVectorLayer: useVectorLayer,
      hasOnlineLayer: hasOnlineLayer,
      overlayProvider: overlayProvider,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = campusViewportForWidth(constraints.maxWidth);
        if (viewport != CampusViewportClass.mobile) {
          final sidePanelWidth =
              viewport == CampusViewportClass.desktop ? 360.0 : 310.0;
          final settingsDrawerWidth =
              math.min(320.0, constraints.maxWidth * 0.42);
          final showDockedPanel = widget.showControls &&
              widget.showSidePanel &&
              (_isSidePanelOpen ||
                  selectedBuilding != null ||
                  selectedPoi != null ||
                  currentRoute != null ||
                  _activeCategory != null ||
                  _showParkingAndAccessLayer);

          return Row(
            children: [
              if (showDockedPanel)
                CampusSidePanel(
                  width: sidePanelWidth,
                  controller: _controller,
                  theme: _effectiveTheme,
                  headerTitle: exploreHeaderTitle,
                  filteredPlaces: filteredPlaces,
                  activeCategory: _activeCategory,
                  showParkingAndAccessLayer: _showParkingAndAccessLayer,
                  searchController: _searchController,
                  searchFocusNode: _searchFocusNode,
                  searchResults: searchResults,
                  onQueryChanged: _onSearchQueryChanged,
                  onClearSearch: _clearSearchQueryOnly,
                  onResultSelected: _onSearchResultSelected,
                  onCategorySelected: _selectCategory,
                  onPlaceTapped: _onPlaceItemTapped,
                  onClearSelectionAndFilters: _clearSelectionAndFilters,
                  onNavigate: (mode) => _navigateToDestination(
                    building: selectedBuilding,
                    poi: selectedPoi,
                    mode: mode,
                    forceOriginPicker: true,
                    popModal: false,
                  ),
                  onNavigateWithCustomOrigin: (mode) =>
                      _navigateToDestination(
                    building: selectedBuilding,
                    poi: selectedPoi,
                    mode: mode,
                    forceOriginPicker: true,
                    popModal: false,
                  ),
                  onModeSelected: _handleModeSelected,
                  onStopNavigation: () {
                    _controller.clearRoute();
                    widget.onClearRoute?.call();
                  },
                  onRecenterRoute: _handleLocationTap,
                  onCollapse: () {
                    setState(() {
                      _isSidePanelOpen = false;
                      _activeCategory = null;
                      _showParkingAndAccessLayer = false;
                    });
                    _controller.selectBuilding(null);
                  },
                  onToggleDarkMode: widget.showThemeToggle ? widget.onToggleDarkMode : null,
                  isSettingsOpen: _isSettingsOpen,
                  onOpenSettingsTap: widget.showSettingsButton
                      ? () => _openSettings(true)
                      : null,
                  detailFooter: widget.detailSheetFooterBuilder?.call(
                    context,
                    selectedBuilding,
                    selectedPoi,
                  ),
                  placeCardBuilder: widget.placeCardBuilder,
                ),
              Expanded(
                child: Stack(
                  children: [
                    mapCanvas,
                    // Vista flotante estilo Google Maps Web cuando no hay panel abierto
                    if (widget.showControls &&
                        !showDockedPanel &&
                        (widget.showSearchBar || widget.showCategoryChips))
                      Positioned(
                        top: 12.0,
                        left: 12.0,
                        right: (_isSettingsOpen ? settingsDrawerWidth : 0.0) +
                            12.0,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.showSearchBar)
                              SizedBox(
                                width: viewport == CampusViewportClass.desktop
                                    ? 356.0
                                    : 290.0,
                                child: CampusSearchOverlay(
                                  floating: true,
                                  useTopSafeArea: false,
                                  isExpanded: _isSearchExpanded,
                                  hasSelectionOrFilter:
                                      selectedBuilding != null ||
                                          selectedPoi != null,
                                  searchController: _searchController,
                                  searchFocusNode: _searchFocusNode,
                                  results: searchResults,
                                  showResultsInline: true,
                                  theme: _effectiveTheme,
                                  onExpandSearch: () {
                                    setState(() => _isSearchExpanded = true);
                                    _searchFocusNode.requestFocus();
                                  },
                                  onClearSelectionAndFilters:
                                      _clearSelectionAndFilters,
                                  onQueryChanged: _onSearchQueryChanged,
                                  onCloseSearch: _clearSearchQueryOnly,
                                  onResultSelected: _onSearchResultSelected,
                                  onOpenSettingsTap: widget.showSettingsButton
                                      ? () => _openSettings(true)
                                      : null,
                                  onToggleDarkMode: widget.showThemeToggle ? widget.onToggleDarkMode : null,
                                ),
                              ),
                            if (widget.showCategoryChips)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 15.0),
                                  child: CampusCategoryBar(
                                    floating: true,
                                    selectedCategory: _activeCategory,
                                    theme: _effectiveTheme,
                                    onCategorySelected: (cat) {
                                      _selectCategory(cat);
                                      if (cat != null && widget.showSidePanel) {
                                        setState(() => _isSidePanelOpen = true);
                                      }
                                    },
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (widget.showControls && widget.showMapControls)
                      Positioned(
                        right:
                            (_isSettingsOpen ? settingsDrawerWidth : 0.0) + 12.0,
                        bottom: bottomSafePadding + 14.0,
                        child: CampusMapControls(
                          theme: _effectiveTheme,
                          isCompassHeadingUp: _controller.followUserHeading,
                          mapRotationDegrees: currentMapRotation,
                          showZoomControls: widget.showZoomControls ?? true,
                          onOpenLayersSheet: widget.showLayersButton
                              ? _openLayersSheet
                              : null,
                          onOpenSettingsTap: widget.showSettingsButton &&
                                  !showDockedPanel &&
                                  !widget.showSearchBar
                              ? () => _openSettings(true)
                              : null,
                          onLocationTap: _handleLocationTap,
                          onCompassTap: _handleCompassTap,
                          onZoomIn: () => _zoomBy(0.75),
                          onZoomOut: () => _zoomBy(-0.75),
                        ),
                      ),
                    if (widget.showControls && _isSettingsOpen)
                      Positioned(
                        top: 0.0,
                        right: 0.0,
                        bottom: 0.0,
                        width: settingsDrawerWidth,
                        child: CampusSettingsPanel(
                          embedded: true,
                          controller: _controller,
                          theme: _effectiveTheme,
                          showParkingAndAccessLayer:
                              _showParkingAndAccessLayer,
                          onToggleParkingLayer: _setParkingAndAccessLayer,
                          onReportIncidentTap: _openReportIncidentSheet,
                          onArViewTap:
                              widget.onArViewTap == null ? null : _handleArTap,
                          onPrecacheTap: _handlePrecacheTap,
                          settingsExtraBuilder: widget.settingsExtraBuilder,
                          attributionText: attributionText,
                          attributionUrl: attributionUrl,
                          onAttributionTap: widget.onAttributionTap,
                          onClose: () =>
                              setState(() => _isSettingsOpen = false),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        }

        // Vista móvil estilo Google Maps / Waze: mapa al 100% con barra
        // flotante compacta, chips horizontales y controles mínimos.
        return Stack(
          children: [
            Positioned.fill(child: mapCanvas),
            if (currentRoute != null)
              Positioned(
                top: 0.0,
                left: 0.0,
                right: 0.0,
                child: TurnByTurnBanner(
                  flushTop: widget.useTopSafeArea,
                  showRouteMetrics: false,
                  showLeadingIcon: false,
                  route: currentRoute,
                  theme: _effectiveTheme,
                  trackingState: _controller.navigationTrackingState,
                ),
              )
            else if (widget.showControls &&
                (widget.showSearchBar || widget.showCategoryChips))
              Positioned(
                top: 0.0,
                left: 0.0,
                right: 0.0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.showSearchBar)
                      CampusSearchOverlay(
                        floating: true,
                        useTopSafeArea: widget.useTopSafeArea,
                        isExpanded: _isSearchExpanded,
                        hasSelectionOrFilter:
                            selectedBuilding != null || selectedPoi != null,
                        searchController: _searchController,
                        searchFocusNode: _searchFocusNode,
                        results: searchResults,
                        showResultsInline: true,
                        theme: _effectiveTheme,
                        onExpandSearch: () {
                          setState(() => _isSearchExpanded = true);
                          _searchFocusNode.requestFocus();
                        },
                        onClearSelectionAndFilters: _clearSelectionAndFilters,
                        onQueryChanged: _onSearchQueryChanged,
                        onCloseSearch: _clearSearchQueryOnly,
                        onResultSelected: _onSearchResultSelected,
                        onOpenSettingsTap: widget.showSettingsButton
                            ? () => _openSettings(false)
                            : null,
                        onToggleDarkMode: widget.showThemeToggle ? widget.onToggleDarkMode : null,
                      ),
                    if (widget.showCategoryChips && searchResults.isEmpty) ...[
                      SizedBox(
                        height: widget.showSearchBar ? 8.0 : 10.0,
                      ),
                      if (!widget.showSearchBar && widget.useTopSafeArea)
                        SafeArea(
                          bottom: false,
                          child: CampusCategoryBar(
                            floating: true,
                            selectedCategory: _activeCategory,
                            theme: _effectiveTheme,
                            onCategorySelected: _selectCategory,
                          ),
                        )
                      else
                        CampusCategoryBar(
                          floating: true,
                          selectedCategory: _activeCategory,
                          theme: _effectiveTheme,
                          onCategorySelected: _selectCategory,
                        ),
                    ],
                  ],
                ),
              ),
            if (widget.showControls && widget.showMapControls)
              Positioned(
                right: 12.0,
                bottom: bottomObstacleHeight + 14.0,
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: CampusMapControls(
                    theme: _effectiveTheme,
                    isCompassHeadingUp: _controller.followUserHeading,
                    mapRotationDegrees: currentMapRotation,
                    showZoomControls: widget.showZoomControls ?? false,
                    onOpenLayersSheet:
                        widget.showLayersButton ? _openLayersSheet : null,
                    onOpenSettingsTap: null,
                    onLocationTap: isRouteActive ? null : _handleLocationTap,
                    onCompassTap: _handleCompassTap,
                    onZoomIn: () => _zoomBy(0.75),
                    onZoomOut: () => _zoomBy(-0.75),
                  ),
                ),
              ),
            if (isRouteActive)
              Positioned(
                left: 0.0,
                right: 0.0,
                bottom: 0.0,
                child: Column(
                  key: _routeCardKey,
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.showControls)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          12.0,
                          0.0,
                          12.0,
                          8.0,
                        ),
                        child: SafeArea(
                          top: false,
                          bottom: currentRoute == null,
                          child: CampusNavigationModeSelector(
                            activeMode: _controller.navigationMode,
                            theme: _effectiveTheme,
                            hasCoveredPaths: _controller.hasCoveredPaths,
                            onModeSelected: _handleModeSelected,
                          ),
                        ),
                      ),
                    if (currentRoute != null)
                      ActiveRouteSummaryCard(
                        flushBottom: true,
                        route: currentRoute,
                        destinationName: selectedPoi?.name ??
                            selectedBuilding?.name ??
                            'Destino',
                        trackingState: _controller.navigationTrackingState,
                        theme: _effectiveTheme,
                        onRecenter: _handleLocationTap,
                        onOpenSettings: widget.showSettingsButton
                            ? () => _openSettings(false)
                            : null,
                        onStopNavigation: () {
                          _controller.clearRoute();
                          widget.onClearRoute?.call();
                        },
                      ),
                  ],
                ),
              )
            else if (showExplorePanel)
              Positioned(
                left: 0.0,
                right: 0.0,
                bottom: 0.0,
                child: CampusExploreSheet(
                  panelKey: _bottomPanelKey,
                  headerTitle: exploreHeaderTitle,
                  places: filteredPlaces,
                  selectedBuildingId: selectedBuilding?.id,
                  selectedPoiId: selectedPoi?.id,
                  selectedCategory: _activeCategory,
                  theme: _effectiveTheme,
                  showCategoryBar: !widget.showCategoryChips,
                  onClose: widget.showExploreSheet
                      ? null
                      : () {
                          setState(() {
                            _activeCategory = null;
                            _showParkingAndAccessLayer = false;
                          });
                        },
                  onCategorySelected: _selectCategory,
                  onPlaceTapped: _onPlaceItemTapped,
                  placeCardBuilder: widget.placeCardBuilder,
                  onShowAllPressed: () => showAllCampusPlacesModal(
                    context: context,
                    title: exploreHeaderTitle,
                    items: filteredPlaces,
                    theme: _effectiveTheme,
                    onPlaceSelected: _onPlaceItemTapped,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
