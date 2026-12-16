import 'package:latlong2/latlong.dart' hide DistanceCalculator;
import '../core/algorithms/a_star.dart';
import '../core/algorithms/snap_to_path.dart';
import '../core/algorithms/spatial_grid_index.dart';
import '../core/utils/distance_calculator.dart';
import '../models/campus_building.dart';
import '../models/campus_incident.dart';
import '../models/campus_node.dart';
import '../models/campus_route.dart';
import '../models/navigation_mode.dart';
import 'campus_data_repository.dart';

class RouteEngine {
  final CampusDataRepository repository;
  late final List<PathSegment> _pathSegments;
  late final SpatialGridIndex<PathSegment> _segmentIndex;
  late final SpatialGridIndex<CampusNode> _allNodesIndex;
  late final SpatialGridIndex<CampusNode> _roadwayNodesIndex;
  late final SpatialGridIndex<CampusBuilding> _buildingsIndex;

  RouteEngine({required this.repository}) {
    _initPathSegmentsAndIndices();
  }

  void _initPathSegmentsAndIndices() {
    final segments = <PathSegment>[];
    final segIndex = SpatialGridIndex<PathSegment>();
    final allNodesIdx = SpatialGridIndex<CampusNode>();
    final roadwayNodesIdx = SpatialGridIndex<CampusNode>();
    final buildingsIdx = SpatialGridIndex<CampusBuilding>();

    for (final edge in repository.edges) {
      final startNode = repository.nodesById[edge.source];
      final endNode = repository.nodesById[edge.target];
      if (startNode != null && endNode != null) {
        final seg = PathSegment(
          start: startNode.location,
          end: endNode.location,
          edge: edge,
        );
        segments.add(seg);
        segIndex.insertSegment(seg.start, seg.end, seg);
      }
    }

    for (final node in repository.nodes) {
      allNodesIdx.insertPoint(node.location, node);
      final edges = repository.adjacencyList[node.id] ?? const [];
      if (edges.any((e) => e.type == 'roadway')) {
        roadwayNodesIdx.insertPoint(node.location, node);
      }
    }

    for (final b in repository.buildings) {
      buildingsIdx.insertPoint(b.center, b);
    }

    _pathSegments = segments;
    _segmentIndex = segIndex;
    _allNodesIndex = allNodesIdx;
    _roadwayNodesIndex = roadwayNodesIdx;
    _buildingsIndex = buildingsIdx;
  }

  String? _nearestLandmarkName(LatLng point) {
    final candidates = _buildingsIndex.queryRadius(point, 45.0);
    if (candidates.isEmpty) return null;

    CampusBuilding? nearest;
    var bestDist = double.infinity;
    for (final b in candidates) {
      final d = DistanceCalculator.haversineDistance(point, b.center);
      if (d <= 45.0 && d < bestDist) {
        bestDist = d;
        nearest = b;
      }
    }
    return nearest?.name;
  }

  SnapResult snapCoordinate(
    LatLng point, {
    double maxRadiusMeters = SnapToPath.defaultMaxRadiusMeters,
  }) {
    if (_pathSegments.isEmpty) {
      return SnapToPath.snapPoint(
        point,
        const [],
        maxRadiusMeters: maxRadiusMeters,
      );
    }

    if (!maxRadiusMeters.isFinite) {
      return SnapToPath.snapPoint(
        point,
        _pathSegments,
        maxRadiusMeters: maxRadiusMeters,
      );
    }

    final candidates = _segmentIndex.queryRadius(point, maxRadiusMeters);
    if (candidates.isNotEmpty) {
      final result = SnapToPath.snapPoint(
        point,
        candidates,
        maxRadiusMeters: maxRadiusMeters,
      );
      if (result.isSnapped) {
        return result;
      }
    }

    return SnapToPath.snapPoint(
      point,
      _pathSegments,
      maxRadiusMeters: maxRadiusMeters,
    );
  }

  CampusRoute? findRoute({
    required LatLng origin,
    required String destinationId,
    NavigationMode mode = NavigationMode.pedestrian,
    List<CampusIncident> activeIncidents = const [],
  }) {
    if (!repository.isLoaded || repository.nodes.isEmpty) {
      return null;
    }

    final snap = snapCoordinate(origin);
    final effectiveOrigin = snap.point;

    final startNode = _findNearestNode(effectiveOrigin, mode: mode);
    if (startNode == null) {
      return null;
    }

    final targetNodeIds = _resolveDestinationNodeIds(
      destinationId,
      referenceOrigin: effectiveOrigin,
      mode: mode,
    );

    if (targetNodeIds.isEmpty) {
      return null;
    }

    final aStar = AStar(
      nodes: repository.nodesById,
      adjacencyList: repository.adjacencyList,
    );

    final route = aStar.findShortestPath(
      startNodeId: startNode.id,
      targetNodeIds: targetNodeIds,
      mode: mode,
      activeIncidents: activeIncidents,
      landmarkResolver: _nearestLandmarkName,
    );

    if (route == null) {
      return null;
    }

    final allPoints = <LatLng>[];
    if (DistanceCalculator.haversineDistance(origin, route.points.first) > 2.0) {
      allPoints.add(origin);
    }
    allPoints.addAll(route.points);

    return CampusRoute(
      points: allPoints,
      nodes: route.nodes,
      edges: route.edges,
      totalDistance: route.totalDistance,
      estimatedTimeMinutes: route.estimatedTimeMinutes,
      mode: route.mode,
      steps: route.steps,
    );
  }

  /// Calcula rutas alternativas comparables entre [modes] (por defecto
  /// peatonal, accesible y techada), eliminando trazados duplicados y
  /// ordenando por tiempo estimado.
  List<CampusRoute> findAlternativeRoutes({
    required LatLng origin,
    required String destinationId,
    List<NavigationMode> modes = const [
      NavigationMode.pedestrian,
      NavigationMode.accessible,
      NavigationMode.covered,
    ],
    List<CampusIncident> activeIncidents = const [],
  }) {
    final results = <CampusRoute>[];
    final seenSignatures = <String>{};

    for (final mode in modes) {
      final route = findRoute(
        origin: origin,
        destinationId: destinationId,
        mode: mode,
        activeIncidents: activeIncidents,
      );
      if (route == null) continue;
      final signature =
          '${mode.name}:${route.nodes.map((n) => n.id).join(',')}';
      if (seenSignatures.add(signature)) {
        results.add(route);
      }
    }

    results.sort(
      (a, b) => a.estimatedTimeMinutes.compareTo(b.estimatedTimeMinutes),
    );
    return results;
  }

  CampusRoute? findRouteBetweenBuildings({
    required String originBuildingId,
    required String destinationBuildingId,
    NavigationMode mode = NavigationMode.pedestrian,
    List<CampusIncident> activeIncidents = const [],
  }) {
    final originBuilding = repository.buildingsById[originBuildingId];
    if (originBuilding == null) return null;

    final candidateOrigins = originBuilding.entrances.isNotEmpty
        ? originBuilding.entrances.map((e) => e.location).toList()
        : [originBuilding.center];

    CampusRoute? bestRoute;
    for (final originLoc in candidateOrigins) {
      final route = findRoute(
        origin: originLoc,
        destinationId: destinationBuildingId,
        mode: mode,
        activeIncidents: activeIncidents,
      );
      if (route != null) {
        if (bestRoute == null || route.totalDistance < bestRoute.totalDistance) {
          bestRoute = route;
        }
      }
    }

    return bestRoute;
  }

  Set<String> _resolveDestinationNodeIds(
    String destinationId, {
    required LatLng referenceOrigin,
    required NavigationMode mode,
  }) {
    final building = repository.buildingsById[destinationId];
    if (building != null) {
      return _getNodeIdsForBuilding(building, referenceOrigin: referenceOrigin);
    }

    final poi = repository.poisById[destinationId];
    if (poi != null) {
      final parentBuilding = repository.buildingsById[poi.buildingId];
      if (parentBuilding != null) {
        return _getNodeIdsForBuilding(
          parentBuilding,
          referenceOrigin: referenceOrigin,
        );
      }
      if (poi.location != null) {
        final node = _findNearestNode(poi.location!, mode: mode);
        if (node != null) return {node.id};
      }
    }

    if (repository.nodesById.containsKey(destinationId)) {
      return {destinationId};
    }

    final nearest = _findNearestNode(referenceOrigin, mode: mode);
    return nearest != null ? {nearest.id} : const <String>{};
  }

  Set<String> _getNodeIdsForBuilding(
    CampusBuilding building, {
    required LatLng referenceOrigin,
  }) {
    final targetIds = <String>{};

    if (building.entrances.isNotEmpty) {
      final sortedEntrances = List<BuildingEntrance>.from(building.entrances);
      sortedEntrances.sort((a, b) {
        final distA = DistanceCalculator.haversineDistance(
          referenceOrigin,
          a.location,
        );
        final distB = DistanceCalculator.haversineDistance(
          referenceOrigin,
          b.location,
        );
        return distA.compareTo(distB);
      });

      for (final entrance in sortedEntrances) {
        if (entrance.nearestNodeId != null &&
            repository.nodesById.containsKey(entrance.nearestNodeId)) {
          targetIds.add(entrance.nearestNodeId!);
        } else {
          final nearNode = _findNearestNode(entrance.location);
          if (nearNode != null) {
            targetIds.add(nearNode.id);
          }
        }
      }
    }

    if (targetIds.isEmpty) {
      final centerNode = _findNearestNode(building.center);
      if (centerNode != null) {
        targetIds.add(centerNode.id);
      }
    }

    return targetIds;
  }

  CampusNode? _findNearestNode(
    LatLng point, {
    NavigationMode mode = NavigationMode.pedestrian,
  }) {
    final index =
        mode == NavigationMode.vehicle ? _roadwayNodesIndex : _allNodesIndex;

    return index.findNearest(
      target: point,
      distanceOf: (node) =>
          DistanceCalculator.haversineDistance(point, node.location),
    );
  }
}
