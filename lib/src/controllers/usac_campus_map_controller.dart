import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide NavigationMode;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide DistanceCalculator;
import '../core/utils/distance_calculator.dart';
import '../engine/campus_community_repository.dart';
import '../engine/campus_data_repository.dart';
import '../engine/campus_incident_repository.dart';
import '../engine/campus_ota_service.dart';
import '../engine/realtime_navigation_engine.dart';
import '../engine/route_engine.dart';
import '../engine/search_engine.dart';
import '../models/campus_building.dart';
import '../models/campus_incident.dart';
import '../models/campus_poi.dart';
import '../models/campus_route.dart';
import '../models/campus_tile_config.dart';
import '../models/navigation_mode.dart';
import '../models/navigation_tracking_state.dart';
import '../presentation/offline/campus_disk_tile_provider.dart';

export '../models/campus_tile_config.dart'
    show CampusMapLayerType, CampusMapLayerTypeX;

class UsacCampusMapController extends ChangeNotifier {
  final CampusDataRepository repository;
  final MapController mapController;

  late RouteEngine _routeEngine;
  late SearchEngine _searchEngine;
  RealtimeNavigationEngine? _navigationEngine;

  bool _isLoading = false;
  bool _isLoaded = false;
  CampusRoute? _currentRoute;
  List<CampusRoute> _alternativeRoutes = const [];
  CampusBuilding? _selectedBuilding;
  CampusBuilding? _currentOriginBuilding;
  LatLng? _currentOriginLocation;
  String? _currentDestinationId;
  CampusPoi? _selectedPoi;
  int _selectedFloor = 1;
  LatLng? _userLocation;
  double? _userHeading;
  String _searchQuery = '';
  List<SearchResult> _searchResults = const [];
  NavigationMode _navigationMode = NavigationMode.pedestrian;
  NavigationTrackingState? _navigationTrackingState;
  void Function(String prompt)? onVoicePrompt;
  bool _followUserHeading = false;
  bool _trackLiveGpsOnRoute = true;
  CampusCommunityRepository _communityRepository =
      CampusCommunityRepository.instance;
  CampusIncidentRepository _incidentRepository =
      InMemoryCampusIncidentRepository.isolated();

  CampusMapLayerType _mapLayer = CampusMapLayerType.hybrid;
  CampusTileSourcesConfig _tileSources;
  bool _showBuildingPolygons = true;
  bool _isDownloadingCampusCache = false;
  double _cacheDownloadProgress = 0.0;
  int _tileCacheSizeBytes = 0;
  final Map<CampusMapLayerType, CampusDiskTileProvider> _diskTileProviders = {};
  final Map<CampusMapLayerType, CampusDiskTileProvider>
      _diskOverlayTileProviders = {};
  final CampusDiskTileProvider Function(CampusMapLayerType)?
      _diskTileProviderBuilder;

  UsacCampusMapController({
    CampusDataRepository? repository,
    MapController? mapController,
    this.onVoicePrompt,
    CampusCommunityRepository? communityRepository,
    CampusIncidentRepository? incidentRepository,
    CampusTileSourcesConfig? tileSources,
    CampusDiskTileProvider Function(CampusMapLayerType)?
        diskTileProviderBuilder,
  })  : repository = repository ?? CampusDataRepository(),
        mapController = mapController ?? MapController(),
        _communityRepository =
            communityRepository ?? CampusCommunityRepository.instance,
        _incidentRepository =
            incidentRepository ?? InMemoryCampusIncidentRepository.isolated(),
        _tileSources = tileSources ?? CampusTileSourcesConfig.defaultDevSources,
        _diskTileProviderBuilder = diskTileProviderBuilder {
    _routeEngine = RouteEngine(repository: this.repository);
    _searchEngine = SearchEngine(repository: this.repository);
  }

  bool get isLoading => _isLoading;
  bool get isLoaded => _isLoaded;
  CampusRoute? get currentRoute => _currentRoute;
  List<CampusRoute> get alternativeRoutes => _alternativeRoutes;
  CampusBuilding? get selectedBuilding => _selectedBuilding;
  CampusPoi? get selectedPoi => _selectedPoi;
  int get selectedFloor => _selectedFloor;
  LatLng? get userLocation => _userLocation;
  double? get userHeading => _userHeading;
  String get searchQuery => _searchQuery;
  List<SearchResult> get searchResults => _searchResults;
  NavigationMode get navigationMode => _navigationMode;
  RouteEngine get routeEngine => _routeEngine;
  SearchEngine get searchEngine => _searchEngine;
  RealtimeNavigationEngine? get navigationEngine => _navigationEngine;
  NavigationTrackingState? get navigationTrackingState =>
      _navigationTrackingState;
  bool get isNavigating => _navigationEngine?.isNavigating ?? false;
  List<CampusBuilding> get buildings => repository.buildings;
  List<LatLng> get boundary => repository.boundary;
  bool get followUserHeading => _followUserHeading;
  CampusCommunityRepository get communityRepository => _communityRepository;
  CampusIncidentRepository get incidentRepository => _incidentRepository;
  List<CampusIncident> get activeIncidents =>
      _incidentRepository.getActiveIncidents();
  CampusMapLayerType get mapLayer => _mapLayer;
  CampusTileSourcesConfig get tileSources => _tileSources;
  bool get hasCoveredPaths => repository.hasCoveredPaths;
  bool get showBuildingPolygons => _showBuildingPolygons;
  bool get isDownloadingCampusCache => _isDownloadingCampusCache;
  double get cacheDownloadProgress => _cacheDownloadProgress;
  int get tileCacheSizeBytes => _tileCacheSizeBytes;
  double get tileCacheSizeMb => _tileCacheSizeBytes / (1024 * 1024);

  bool canPrecacheLayer([CampusMapLayerType? layer]) {
    if (kIsWeb && _diskTileProviderBuilder == null) return false;
    return _tileSources.canPrecache(layer ?? _mapLayer);
  }

  void setTileSources(CampusTileSourcesConfig sources, {bool notify = true}) {
    if (_tileSources == sources) return;
    for (final provider in _diskTileProviders.values) {
      provider.dispose();
    }
    _diskTileProviders.clear();
    for (final provider in _diskOverlayTileProviders.values) {
      provider.dispose();
    }
    _diskOverlayTileProviders.clear();
    _tileSources = sources;
    if (notify) {
      notifyListeners();
    }
  }

  CampusDiskTileProvider diskTileProviderForLayer(CampusMapLayerType type) {
    return _diskTileProviders.putIfAbsent(
      type,
      () => _diskTileProviderBuilder != null
          ? _diskTileProviderBuilder(type)
          : CampusDiskTileProvider(
              layer: type,
              tileConfig: _tileSources.configFor(type),
            ),
    );
  }

  CampusDiskTileProvider? diskOverlayTileProviderForLayer(
    CampusMapLayerType type,
  ) {
    final cfg = _tileSources.configFor(type);
    final overlayUrl = cfg?.overlayUrlTemplate;
    if (overlayUrl == null || overlayUrl.isEmpty) {
      return null;
    }
    return _diskOverlayTileProviders.putIfAbsent(
      type,
      () => CampusDiskTileProvider(
        layer: type,
        tileConfig: cfg,
        useOverlayTemplate: true,
      ),
    );
  }

  void setMapLayer(CampusMapLayerType type) {
    if (_mapLayer != type) {
      _mapLayer = type;
      notifyListeners();
    }
  }

  void toggleBuildingPolygons() {
    _showBuildingPolygons = !_showBuildingPolygons;
    notifyListeners();
  }

  Future<void> refreshTileCacheSize() async {
    final provider = diskTileProviderForLayer(_mapLayer);
    _tileCacheSizeBytes = await provider.getCacheSizeBytes();
    notifyListeners();
  }

  Future<void> precacheUsacCampusLayer({CampusMapLayerType? layer}) async {
    final targetLayer = layer ?? _mapLayer;
    if (targetLayer == CampusMapLayerType.offline ||
        _isDownloadingCampusCache ||
        !canPrecacheLayer(targetLayer)) {
      return;
    }

    _isDownloadingCampusCache = true;
    _cacheDownloadProgress = 0.0;
    notifyListeners();

    try {
      final cfg = _tileSources.configFor(targetLayer);
      final provider = diskTileProviderForLayer(targetLayer);
      await provider.precacheArea(
        targetLayer: targetLayer,
        configOverride: cfg,
        onProgress: (progress) {
          _cacheDownloadProgress = progress;
          notifyListeners();
        },
      );
      final overlayProvider = diskOverlayTileProviderForLayer(targetLayer);
      if (overlayProvider != null) {
        await overlayProvider.precacheArea(
          targetLayer: targetLayer,
          configOverride: cfg,
        );
      }
      _tileCacheSizeBytes = await provider.getCacheSizeBytes();
    } finally {
      _isDownloadingCampusCache = false;
      notifyListeners();
    }
  }

  Future<void> clearTileCache() async {
    final provider = diskTileProviderForLayer(_mapLayer);
    await provider.clearCache();
    _tileCacheSizeBytes = 0;
    _cacheDownloadProgress = 0.0;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final provider in _diskTileProviders.values) {
      provider.dispose();
    }
    _diskTileProviders.clear();
    for (final provider in _diskOverlayTileProviders.values) {
      provider.dispose();
    }
    _diskOverlayTileProviders.clear();
    super.dispose();
  }

  set communityRepository(CampusCommunityRepository repo) {
    _communityRepository = repo;
    notifyListeners();
  }

  set incidentRepository(CampusIncidentRepository repo) {
    _incidentRepository = repo;
    notifyListeners();
  }

  Future<CampusIncident> reportIncident({
    required CampusIncidentType type,
    required LatLng location,
    String? title,
    String? description,
    double? radiusMeters,
    Duration? duration,
    String reportedBy = 'Estudiante USAC',
  }) async {
    final created = await _incidentRepository.reportIncidentAsync(
      type: type,
      location: location,
      title: title,
      description: description,
      radiusMeters: radiusMeters,
      duration: duration,
      reportedBy: reportedBy,
    );
    if (_currentRoute != null && type.routingPenaltyMultiplier > 1.0) {
      setNavigationMode(_navigationMode);
    } else {
      notifyListeners();
    }
    return created;
  }

  Future<void> confirmIncident(String incidentId) async {
    await _incidentRepository.confirmIncidentAsync(incidentId);
    notifyListeners();
  }

  Future<void> refreshIncidents() async {
    await _incidentRepository.refreshIncidents();
    notifyListeners();
  }

  void setFollowUserHeading(bool follow) {
    if (_followUserHeading != follow) {
      _followUserHeading = follow;
      notifyListeners();
    }
  }

  Future<void> loadData({
    AssetBundle? bundle,
    CampusOtaService? otaService,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      var loadedFromOta = false;
      if (otaService != null) {
        loadedFromOta = await otaService.loadCachedDatasetInto(repository);
      }
      if (!loadedFromOta) {
        await repository.loadFromAssets(bundle: bundle);
      }
      _routeEngine = RouteEngine(repository: repository);
      _searchEngine = SearchEngine(repository: repository);
      _isLoaded = true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Sincroniza el dataset del campus desde un manifiesto OTA remoto y
  /// reconstruye los motores de ruteo y búsqueda en caliente si hubo cambios.
  Future<CampusOtaUpdateResult> syncCampusDataOta({
    required Uri manifestUri,
    CampusOtaService? otaService,
    Map<String, String> headers = const {},
  }) async {
    final service = otaService ?? CampusOtaService();
    final ownsService = otaService == null;
    try {
      final result = await service.checkAndDownloadUpdate(
        manifestUri: manifestUri,
        headers: headers,
      );
      if (result.updated) {
        final loaded = await service.loadCachedDatasetInto(repository);
        if (loaded) {
          _routeEngine = RouteEngine(repository: repository);
          _searchEngine = SearchEngine(repository: repository);
          _isLoaded = true;
          notifyListeners();
        }
      }
      return result;
    } finally {
      if (ownsService) {
        service.dispose();
      }
    }
  }

  CampusRoute? findRoute({
    required LatLng origin,
    required String destinationId,
    NavigationMode? mode,
  }) {
    final effectiveMode = mode ?? _navigationMode;
    _navigationMode = effectiveMode;
    _currentOriginLocation = origin;
    _currentOriginBuilding = null;
    _currentDestinationId = destinationId;
    final incidents = activeIncidents;
    final route = _routeEngine.findRoute(
      origin: origin,
      destinationId: destinationId,
      mode: effectiveMode,
      activeIncidents: incidents,
    );
    _currentRoute = route;
    _alternativeRoutes = route != null
        ? _buildAlternativeRoutes(
            primaryRoute: route,
            origin: origin,
            destinationId: destinationId,
            incidents: incidents,
          )
        : const [];
    if (route != null) {
      final isLiveGpsOrigin = _userLocation != null &&
          DistanceCalculator.haversineDistance(origin, _userLocation!) <= 50.0;
      startRealtimeNavigation(route, autoReroute: isLiveGpsOrigin);
    } else {
      stopRealtimeNavigation();
    }
    notifyListeners();
    return route;
  }

  CampusRoute? startRouteBetweenBuildings({
    required CampusBuilding origin,
    required CampusBuilding destination,
    NavigationMode mode = NavigationMode.pedestrian,
  }) {
    _navigationMode = mode;
    _currentOriginBuilding = origin;
    final originLoc = origin.entrances.isNotEmpty
        ? origin.entrances.first.location
        : origin.center;
    _currentOriginLocation = originLoc;
    _currentDestinationId = destination.id;
    final incidents = activeIncidents;
    final route = _routeEngine.findRouteBetweenBuildings(
      originBuildingId: origin.id,
      destinationBuildingId: destination.id,
      mode: mode,
      activeIncidents: incidents,
    );
    _currentRoute = route;
    _alternativeRoutes = route != null
        ? _buildAlternativeRoutes(
            primaryRoute: route,
            origin: route.points.isNotEmpty ? route.points.first : originLoc,
            destinationId: destination.id,
            incidents: incidents,
          )
        : const [];
    _selectedBuilding = destination;
    if (route != null) {
      startRealtimeNavigation(route, autoReroute: false);
    } else {
      stopRealtimeNavigation();
    }
    notifyListeners();
    return route;
  }

  List<CampusRoute> _buildAlternativeRoutes({
    required CampusRoute primaryRoute,
    required LatLng origin,
    required String destinationId,
    required List<CampusIncident> incidents,
  }) {
    final modes = <NavigationMode>[
      NavigationMode.pedestrian,
      NavigationMode.accessible,
      if (hasCoveredPaths || primaryRoute.mode == NavigationMode.covered)
        NavigationMode.covered,
      if (primaryRoute.mode == NavigationMode.vehicle) NavigationMode.vehicle,
    ];
    final alternatives = _routeEngine.findAlternativeRoutes(
      origin: origin,
      destinationId: destinationId,
      modes: modes,
      activeIncidents: incidents,
    );
    final aligned = <CampusRoute>[];
    var replacedPrimary = false;
    for (final alt in alternatives) {
      if (alt.mode == primaryRoute.mode && !replacedPrimary) {
        aligned.add(primaryRoute);
        replacedPrimary = true;
      } else {
        aligned.add(alt);
      }
    }
    if (!replacedPrimary) {
      aligned.insert(0, primaryRoute);
    }
    return aligned;
  }

  void selectAlternativeRoute(CampusRoute route) {
    _navigationMode = route.mode;
    _currentRoute = route;
    startRealtimeNavigation(route);
    notifyListeners();
  }

  void startRealtimeNavigation(
    CampusRoute route, {
    bool autoReroute = true,
    void Function(String prompt)? onVoicePromptCallback,
  }) {
    _currentRoute = route;
    _trackLiveGpsOnRoute = autoReroute;
    _navigationEngine = RealtimeNavigationEngine(
      rerouteCooldown: const Duration(seconds: 6),
      onVoicePrompt: onVoicePromptCallback ?? onVoicePrompt,
      onStateUpdated: (state) {
        _navigationTrackingState = state;
        notifyListeners();
      },
      onDeviationDetected: (oldRoute, currentLocation) {
        if (autoReroute && _currentDestinationId != null) {
          final newRoute = _routeEngine.findRoute(
            origin: currentLocation,
            destinationId: _currentDestinationId!,
            mode: _navigationMode,
            activeIncidents: activeIncidents,
          );
          if (newRoute != null) {
            _currentRoute = newRoute;
            _navigationEngine?.updateRoute(newRoute);
            notifyListeners();
          }
        }
      },
      onDestinationReached: () {
        notifyListeners();
      },
    );

    _navigationEngine!.startNavigation(route);
    if (autoReroute && _userLocation != null) {
      _navigationEngine!.updatePosition(
        _userLocation!,
        heading: _userHeading,
      );
    }
    notifyListeners();
  }

  void stopRealtimeNavigation() {
    _navigationEngine?.stopNavigation();
    _navigationEngine = null;
    _navigationTrackingState = null;
    notifyListeners();
  }

  void updateRealtimeUserPosition(
    LatLng location, {
    double? heading,
    double? speed,
  }) {
    _userLocation = location;
    if (heading != null) {
      _userHeading = heading;
    }
    if (_trackLiveGpsOnRoute &&
        _navigationEngine != null &&
        _navigationEngine!.isNavigating) {
      _navigationEngine!.updatePosition(
        location,
        heading: heading ?? _userHeading,
        speed: speed,
      );
    }
    if (_followUserHeading && _userHeading != null) {
      try {
        mapController.rotate(-_userHeading!);
        mapController.move(location, mapController.camera.zoom);
      } catch (_) {}
    }
    notifyListeners();
  }

  List<SearchResult> search(String query, {String? category}) {
    _searchQuery = query;
    _searchResults = _searchEngine.search(query, category: category);
    notifyListeners();
    return _searchResults;
  }

  void clearSearch() {
    if (_searchQuery.isEmpty && _searchResults.isEmpty) return;
    _searchQuery = '';
    _searchResults = const [];
    notifyListeners();
  }

  void selectBuilding(String? buildingId) {
    if (buildingId == null) {
      _selectedBuilding = null;
      _selectedFloor = 1;
      _selectedPoi = null;
    } else {
      _selectedBuilding = repository.buildingsById[buildingId];
      _selectedFloor = 1;
      _selectedPoi = null;
      if (_selectedBuilding != null) {
        try {
          mapController.move(_selectedBuilding!.center, 17.5);
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  void highlightBuilding(String buildingId) {
    selectBuilding(buildingId);
  }

  void selectFloor(int level) {
    _selectedFloor = level;
    _selectedPoi = null;
    notifyListeners();
  }

  void selectPoi(CampusPoi? poi) {
    _selectedPoi = poi;
    if (poi != null) {
      _selectedFloor = poi.floorLevel;
      if (_selectedBuilding?.id != poi.buildingId) {
        _selectedBuilding = repository.buildingsById[poi.buildingId];
      }
    }
    notifyListeners();
  }

  void updateUserHeading(double heading) {
    _userHeading = heading;
    if (_followUserHeading) {
      try {
        mapController.rotate(-heading);
      } catch (_) {}
    }
    notifyListeners();
  }

  void clearRoute() {
    stopRealtimeNavigation();
    _currentRoute = null;
    _alternativeRoutes = const [];
    _currentOriginBuilding = null;
    _currentOriginLocation = null;
    _currentDestinationId = null;
    notifyListeners();
  }

  void updateUserLocation(LatLng location, {double? heading}) {
    updateRealtimeUserPosition(location, heading: heading);
  }

  void setNavigationMode(NavigationMode mode) {
    _navigationMode = mode;
    if (_currentRoute != null) {
      if (_currentOriginBuilding != null && _selectedBuilding != null) {
        startRouteBetweenBuildings(
          origin: _currentOriginBuilding!,
          destination: _selectedBuilding!,
          mode: mode,
        );
        return;
      }
      if (_currentOriginLocation != null && _currentDestinationId != null) {
        findRoute(
          origin: _currentOriginLocation!,
          destinationId: _currentDestinationId!,
          mode: mode,
        );
        return;
      }
      if (_userLocation != null && _selectedBuilding != null) {
        findRoute(
          origin: _userLocation!,
          destinationId: _selectedBuilding!.id,
          mode: mode,
        );
        return;
      }
    }
    notifyListeners();
  }

  void centerOnUser() {
    if (_userLocation != null) {
      try {
        mapController.move(_userLocation!, 17.5);
      } catch (_) {}
    }
  }

  void centerOnBounds(LatLngBounds bounds) {
    try {
      mapController.fitCamera(
        CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(24.0)),
      );
    } catch (_) {}
  }
}
