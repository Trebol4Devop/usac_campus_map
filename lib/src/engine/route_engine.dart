import 'package:latlong2/latlong.dart' hide DistanceCalculator;
import '../core/algorithms/a_star.dart';
import '../core/algorithms/snap_to_path.dart';
import '../core/algorithms/spatial_grid_index.dart';
import '../core/utils/distance_calculator.dart';
import '../models/campus_building.dart';
import '../models/campus_edge.dart';
import '../models/campus_incident.dart';
import '../models/campus_node.dart';
import '../models/campus_route.dart';
import '../models/navigation_mode.dart';
import 'campus_data_repository.dart';

class RouteEngine {
  final CampusDataRepository repository;
  late final List<PathSegment> _pathSegments;
  late final List<PathSegment> _roadwaySegments;
  late final SpatialGridIndex<PathSegment> _segmentIndex;
  late final SpatialGridIndex<PathSegment> _roadwaySegmentIndex;
  late final SpatialGridIndex<CampusNode> _allNodesIndex;
  late final SpatialGridIndex<CampusNode> _roadwayNodesIndex;
  late final SpatialGridIndex<CampusBuilding> _buildingsIndex;

  RouteEngine({required this.repository}) {
    _initPathSegmentsAndIndices();
  }

  void _initPathSegmentsAndIndices() {
    final segments = <PathSegment>[];
    final roadwaySegments = <PathSegment>[];
    final segIndex = SpatialGridIndex<PathSegment>();
    final roadSegIndex = SpatialGridIndex<PathSegment>();
    final allNodesIdx = SpatialGridIndex<CampusNode>();
    final roadwayNodesIdx = SpatialGridIndex<CampusNode>();
    final buildingsIdx = SpatialGridIndex<CampusBuilding>();

    for (final edge in repository.edges) {
      if (!edge.isWalkable) continue;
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
        if (edge.type == 'roadway') {
          roadwaySegments.add(seg);
          roadSegIndex.insertSegment(seg.start, seg.end, seg);
        }
      }
    }

    for (final node in repository.nodes) {
      allNodesIdx.insertPoint(node.location, node);
      final edges = repository.adjacencyList[node.id] ?? const [];
      if (edges.any((e) => e.type == 'roadway' && e.isWalkable)) {
        roadwayNodesIdx.insertPoint(node.location, node);
      }
    }

    for (final b in repository.buildings) {
      buildingsIdx.insertPoint(b.center, b);
    }

    _pathSegments = segments;
    _roadwaySegments = roadwaySegments;
    _segmentIndex = segIndex;
    _roadwaySegmentIndex = roadSegIndex;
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
    NavigationMode mode = NavigationMode.pedestrian,
  }) {
    final segments =
        mode == NavigationMode.vehicle && _roadwaySegments.isNotEmpty
            ? _roadwaySegments
            : _pathSegments;
    final segIndex =
        mode == NavigationMode.vehicle && _roadwaySegments.isNotEmpty
            ? _roadwaySegmentIndex
            : _segmentIndex;

    if (segments.isEmpty) {
      return SnapToPath.snapPoint(
        point,
        const [],
        maxRadiusMeters: maxRadiusMeters,
      );
    }

    if (!maxRadiusMeters.isFinite) {
      return SnapToPath.snapPoint(
        point,
        segments,
        maxRadiusMeters: maxRadiusMeters,
      );
    }

    final candidates = segIndex.queryRadius(point, maxRadiusMeters);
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
      segments,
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

    final snap = snapCoordinate(origin, mode: mode);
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

    final nodes = List<CampusNode>.from(route.nodes);
    final edges = List<CampusEdge>.from(route.edges);
    final points = List<LatLng>.from(route.points);
    final steps = List<RouteStep>.from(route.steps);
    var totalDistance = route.totalDistance;
    final connectorType =
        mode == NavigationMode.vehicle ? 'roadway' : 'walkway';

    final originGap = DistanceCalculator.haversineDistance(origin, points.first);
    if (originGap > 2.0 && originGap <= 250.0) {
      final originNode = CampusNode(id: '_origin', location: origin);
      edges.insert(
        0,
        CampusEdge(
          source: originNode.id,
          target: nodes.first.id,
          weight: originGap,
          type: connectorType,
        ),
      );
      nodes.insert(0, originNode);
      points.insert(0, origin);
      totalDistance += originGap;
    }

    final destBuilding = _resolveDestinationBuilding(destinationId);
    if (destBuilding != null &&
        destBuilding.entrances.isNotEmpty &&
        mode != NavigationMode.vehicle) {
      final lastNode = nodes.last;
      final entrance = _findMatchingEntrance(destBuilding, lastNode);
      if (entrance != null) {
        final destGap = DistanceCalculator.haversineDistance(
          lastNode.location,
          entrance.location,
        );
        if (destGap > 2.0) {
          final entranceNode = CampusNode(
            id: '_entrance_${entrance.id}',
            location: entrance.location,
          );
          edges.add(
            CampusEdge(
              source: lastNode.id,
              target: entranceNode.id,
              weight: destGap,
              type: 'walkway',
            ),
          );
          nodes.add(entranceNode);
          points.add(entrance.location);
          totalDistance += destGap;
          if (steps.isNotEmpty && steps.last.type == 'arrive') {
            steps[steps.length - 1] = RouteStep(
              instruction: steps.last.instruction,
              distance: 0.0,
              type: 'arrive',
              location: entrance.location,
            );
          }
        }
      }
    }

    final speedMetersPerMinute = mode == NavigationMode.vehicle ? 500.0 : 80.0;
    return CampusRoute(
      points: points,
      nodes: nodes,
      edges: edges,
      totalDistance: totalDistance,
      estimatedTimeMinutes: totalDistance / speedMetersPerMinute,
      mode: route.mode,
      steps: steps,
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

  CampusBuilding? _resolveDestinationBuilding(String destinationId) {
    final direct = repository.buildingsById[destinationId];
    if (direct != null) return direct;
    final poi = repository.poisById[destinationId];
    if (poi != null) {
      return repository.buildingsById[poi.buildingId];
    }
    return null;
  }

  BuildingEntrance? _findMatchingEntrance(
    CampusBuilding building,
    CampusNode lastNode,
  ) {
    if (building.entrances.isEmpty) return null;
    for (final e in building.entrances) {
      if (e.nearestNodeId == lastNode.id) return e;
    }
    BuildingEntrance? closest;
    var bestDist = double.infinity;
    for (final e in building.entrances) {
      final d = DistanceCalculator.haversineDistance(
        lastNode.location,
        e.location,
      );
      if (d < bestDist) {
        bestDist = d;
        closest = e;
      }
    }
    return closest;
  }

  Set<String> _resolveDestinationNodeIds(
    String destinationId, {
    required LatLng referenceOrigin,
    required NavigationMode mode,
  }) {
    final building = repository.buildingsById[destinationId];
    if (building != null) {
      return _getNodeIdsForBuilding(
        building,
        referenceOrigin: referenceOrigin,
        mode: mode,
      );
    }

    final poi = repository.poisById[destinationId];
    if (poi != null) {
      final parentBuilding = repository.buildingsById[poi.buildingId];
      if (parentBuilding != null) {
        return _getNodeIdsForBuilding(
          parentBuilding,
          referenceOrigin: referenceOrigin,
          mode: mode,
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
    NavigationMode mode = NavigationMode.pedestrian,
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
        if (mode != NavigationMode.vehicle &&
            entrance.nearestNodeId != null &&
            repository.nodesById.containsKey(entrance.nearestNodeId)) {
          targetIds.add(entrance.nearestNodeId!);
        } else {
          final nearNode = _findNearestNode(entrance.location, mode: mode);
          if (nearNode != null) {
            targetIds.add(nearNode.id);
          }
        }
      }
    }

    if (targetIds.isEmpty) {
      final centerNode = _findNearestNode(building.center, mode: mode);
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
