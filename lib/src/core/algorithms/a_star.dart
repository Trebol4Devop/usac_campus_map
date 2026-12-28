import 'package:latlong2/latlong.dart' hide DistanceCalculator;

import '../../models/campus_edge.dart';
import '../../models/campus_incident.dart';
import '../../models/campus_node.dart';
import '../../models/campus_route.dart';
import '../../models/navigation_mode.dart';
import '../utils/distance_calculator.dart';
import 'priority_queue.dart';

class AStar {
  final Map<String, CampusNode> nodes;
  final Map<String, List<CampusEdge>> adjacencyList;

  AStar({
    required this.nodes,
    required this.adjacencyList,
  });

  CampusRoute? findShortestPath({
    required String startNodeId,
    required Set<String> targetNodeIds,
    required NavigationMode mode,
    List<CampusIncident> activeIncidents = const [],
    String? Function(LatLng point)? landmarkResolver,
  }) {
    if (!nodes.containsKey(startNodeId) || targetNodeIds.isEmpty) {
      return null;
    }

    final validTargets = targetNodeIds.where(nodes.containsKey).toSet();
    if (validTargets.isEmpty) {
      return null;
    }

    if (validTargets.contains(startNodeId)) {
      final node = nodes[startNodeId]!;
      return CampusRoute(
        points: [node.location],
        nodes: [node],
        edges: const [],
        totalDistance: 0.0,
        estimatedTimeMinutes: 0.0,
        mode: mode,
        steps: [
          RouteStep(
            instruction: 'Se encuentra en el destino',
            distance: 0.0,
            type: 'arrive',
            location: node.location,
          ),
        ],
      );
    }

    final distances = <String, double>{startNodeId: 0.0};
    final previousNode = <String, String>{};
    final previousEdge = <String, CampusEdge>{};
    final openSet = PriorityQueue<String>();
    final closedSet = <String>{};

    openSet.enqueue(
      startNodeId,
      _heuristic(startNodeId, validTargets, mode),
    );

    String? reachedTarget;

    while (openSet.isNotEmpty) {
      final currentId = openSet.dequeue();

      if (validTargets.contains(currentId)) {
        reachedTarget = currentId;
        break;
      }

      if (closedSet.contains(currentId)) {
        continue;
      }
      closedSet.add(currentId);

      final currentDist = distances[currentId] ?? double.infinity;
      final edges = adjacencyList[currentId] ?? const [];

      for (final edge in edges) {
        final neighborId = edge.target;
        if (closedSet.contains(neighborId)) {
          continue;
        }

        final edgeCost = _calculateEdgeWeight(
          edge,
          mode,
          activeIncidents: activeIncidents,
        );
        if (edgeCost == double.infinity) {
          continue;
        }

        final tentativeDist = currentDist + edgeCost;
        final neighborDist = distances[neighborId] ?? double.infinity;

        if (tentativeDist < neighborDist) {
          distances[neighborId] = tentativeDist;
          previousNode[neighborId] = currentId;
          previousEdge[neighborId] = edge;

          final priority =
              tentativeDist + _heuristic(neighborId, validTargets, mode);
          openSet.enqueue(neighborId, priority);
        }
      }
    }

    if (reachedTarget == null) {
      return null;
    }

    return _reconstructRoute(
      startNodeId: startNodeId,
      targetNodeId: reachedTarget,
      previousNode: previousNode,
      previousEdge: previousEdge,
      mode: mode,
      landmarkResolver: landmarkResolver,
    );
  }

  double _calculateEdgeWeight(
    CampusEdge edge,
    NavigationMode mode, {
    List<CampusIncident> activeIncidents = const [],
  }) {
    if (!edge.isWalkable) {
      return double.infinity;
    }

    double baseWeight;
    switch (mode) {
      case NavigationMode.accessible:
        if (edge.type == 'stairs') {
          if (!edge.hasRamp) {
            return double.infinity;
          }
          baseWeight = edge.weight * 1.15;
        } else {
          baseWeight = edge.weight;
        }

      case NavigationMode.covered:
        if (edge.hasRoofCover) {
          baseWeight = edge.weight * 0.4;
        } else {
          baseWeight = edge.weight * 1.5;
        }

      case NavigationMode.vehicle:
        if (edge.type != 'roadway') {
          return double.infinity;
        }
        baseWeight = edge.weight;

      case NavigationMode.pedestrian:
        if (edge.type == 'stairs') {
          baseWeight = edge.weight * 1.05;
        } else if (edge.type == 'roadway') {
          baseWeight = edge.weight * 1.1;
        } else if (edge.type == 'garden_path') {
          baseWeight = edge.weight * 0.98;
        } else {
          baseWeight = edge.weight;
        }
    }

    if (activeIncidents.isEmpty) {
      return baseWeight;
    }

    final startLoc = nodes[edge.source]?.location;
    final endLoc = nodes[edge.target]?.location;
    if (startLoc == null || endLoc == null) {
      return baseWeight;
    }

    final midLoc = LatLng(
      (startLoc.latitude + endLoc.latitude) / 2.0,
      (startLoc.longitude + endLoc.longitude) / 2.0,
    );

    var maxMultiplier = 1.0;
    for (final inc in activeIncidents) {
      final multiplier = inc.type.routingPenaltyMultiplier;
      if (multiplier <= 1.0) continue;

      final hitsEdge =
          DistanceCalculator.haversineDistance(midLoc, inc.location) <=
                  inc.radiusMeters ||
              DistanceCalculator.haversineDistance(startLoc, inc.location) <=
                  inc.radiusMeters ||
              DistanceCalculator.haversineDistance(endLoc, inc.location) <=
                  inc.radiusMeters;

      if (hitsEdge) {
        if (multiplier == double.infinity) {
          return double.infinity;
        }
        if (multiplier > maxMultiplier) {
          maxMultiplier = multiplier;
        }
      }
    }

    return baseWeight * maxMultiplier;
  }

  double _heuristic(
    String fromId,
    Set<String> targetIds,
    NavigationMode mode,
  ) {
    final fromNode = nodes[fromId];
    if (fromNode == null) return double.infinity;

    double minDistance = double.infinity;
    for (final targetId in targetIds) {
      final targetNode = nodes[targetId];
      if (targetNode != null) {
        final d = DistanceCalculator.haversineDistance(
          fromNode.location,
          targetNode.location,
        );
        if (d < minDistance) {
          minDistance = d;
        }
      }
    }

    if (mode == NavigationMode.covered) {
      return minDistance * 0.4;
    }
    return minDistance;
  }

  CampusRoute _reconstructRoute({
    required String startNodeId,
    required String targetNodeId,
    required Map<String, String> previousNode,
    required Map<String, CampusEdge> previousEdge,
    required NavigationMode mode,
    String? Function(LatLng point)? landmarkResolver,
  }) {
    final pathNodeIds = <String>[targetNodeId];
    final pathEdges = <CampusEdge>[];

    var curr = targetNodeId;
    while (curr != startNodeId) {
      final prev = previousNode[curr];
      final edge = previousEdge[curr];
      if (prev == null || edge == null) {
        break;
      }
      pathEdges.add(edge);
      curr = prev;
      pathNodeIds.add(curr);
    }

    final reversedNodeIds = pathNodeIds.reversed.toList();
    final reversedEdges = pathEdges.reversed.toList();

    final pathNodes =
        reversedNodeIds.map((id) => nodes[id]!).toList(growable: false);
    final points = pathNodes.map((n) => n.location).toList(growable: false);

    double totalRealDistance = 0.0;
    for (final edge in reversedEdges) {
      totalRealDistance += edge.weight;
    }

    final speedMetersPerMinute = mode == NavigationMode.vehicle ? 500.0 : 80.0;
    final estimatedMinutes = totalRealDistance / speedMetersPerMinute;

    final steps = _generateSteps(
      pathNodes,
      reversedEdges,
      mode: mode,
      landmarkResolver: landmarkResolver,
    );

    return CampusRoute(
      points: points,
      nodes: pathNodes,
      edges: reversedEdges,
      totalDistance: totalRealDistance,
      estimatedTimeMinutes: estimatedMinutes,
      mode: mode,
      steps: steps,
    );
  }

  String _humanSurfaceLabel(String edgeType) {
    switch (edgeType) {
      case 'roadway':
        return 'la calle';
      case 'covered':
        return 'el pasillo techado';
      case 'corridor':
        return 'el pasillo';
      case 'garden_path':
        return 'el sendero del jardín';
      case 'stairs':
        return 'las gradas';
      case 'walkway':
      default:
        return 'el andador';
    }
  }

  String _effectiveStepType(CampusEdge edge, NavigationMode mode) {
    if (mode == NavigationMode.accessible &&
        edge.type == 'stairs' &&
        edge.hasRamp) {
      return 'ramp';
    }
    return edge.type;
  }

  List<RouteStep> _generateSteps(
    List<CampusNode> routeNodes,
    List<CampusEdge> routeEdges, {
    required NavigationMode mode,
    String? Function(LatLng point)? landmarkResolver,
  }) {
    if (routeNodes.isEmpty) return const [];
    if (routeNodes.length == 1 || routeEdges.isEmpty) {
      return [
        RouteStep(
          instruction: 'Destino',
          distance: 0.0,
          type: 'arrive',
          location: routeNodes.first.location,
        ),
      ];
    }

    final steps = <RouteStep>[];
    var groupType = _effectiveStepType(routeEdges.first, mode);
    var groupAction = groupType == 'ramp'
        ? 'Use la rampa'
        : 'Siga por ${_humanSurfaceLabel(routeEdges.first.type)}';
    var groupDistance = routeEdges.first.weight;
    var groupLocation = routeNodes.first.location;

    String formatInstruction(String action) => action;

    for (int i = 1; i < routeEdges.length; i++) {
      final prevNode = routeNodes[i - 1];
      final currNode = routeNodes[i];
      final nextNode = routeNodes[i + 1];
      final currentEdge = routeEdges[i];
      final currentStepType = _effectiveStepType(currentEdge, mode);

      final bearing1 = DistanceCalculator.calculateBearing(
        prevNode.location,
        currNode.location,
      );
      final bearing2 = DistanceCalculator.calculateBearing(
        currNode.location,
        nextNode.location,
      );

      final diff = ((bearing2 - bearing1 + 540) % 360) - 180;
      final isColinearSameType = currentStepType == groupType &&
          (diff.abs() <= 30.0 ||
              currentEdge.weight < 6.0 ||
              groupDistance < 6.0);

      if (isColinearSameType) {
        groupDistance += currentEdge.weight;
        continue;
      }

      steps.add(
        RouteStep(
          instruction: formatInstruction(groupAction),
          distance: groupDistance,
          type: groupType,
          location: groupLocation,
        ),
      );

      if (currentStepType == 'ramp') {
        groupAction = 'Use la rampa';
      } else if (currentEdge.type == 'stairs') {
        groupAction = 'Use las gradas';
      } else if (currentEdge.hasRoofCover) {
        groupAction = 'Siga por el pasillo techado';
      } else if (diff < -45) {
        groupAction = 'Gire a la izquierda';
      } else if (diff > 45) {
        groupAction = 'Gire a la derecha';
      } else if (diff < -25) {
        groupAction = 'Ligeramente a la izquierda';
      } else if (diff > 25) {
        groupAction = 'Ligeramente a la derecha';
      } else {
        groupAction = 'Siga recto por ${_humanSurfaceLabel(currentEdge.type)}';
      }

      groupType = currentStepType;
      groupDistance = currentEdge.weight;
      groupLocation = currNode.location;
    }

    steps.add(
      RouteStep(
        instruction: formatInstruction(groupAction),
        distance: groupDistance,
        type: groupType,
        location: groupLocation,
      ),
    );

    steps.add(
      RouteStep(
        instruction: 'Ha llegado a su destino',
        distance: 0.0,
        type: 'arrive',
        location: routeNodes.last.location,
      ),
    );

    return steps;
  }
}
