import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' hide DistanceCalculator;

import '../core/utils/distance_calculator.dart';
import '../models/campus_building.dart';
import '../models/campus_edge.dart';
import '../models/campus_node.dart';
import '../models/campus_poi.dart';
import '../models/indoor_floor.dart';

class _RawCampusDatasetStrings {
  final String boundaryStr;
  final String buildingsStr;
  final String graphStr;
  final String poisStr;
  final String? graphOverridesStr;

  const _RawCampusDatasetStrings({
    required this.boundaryStr,
    required this.buildingsStr,
    required this.graphStr,
    required this.poisStr,
    this.graphOverridesStr,
  });
}

class _RawCampusDatasetJson {
  final Map<String, dynamic> boundaryJson;
  final Map<String, dynamic> buildingsJson;
  final Map<String, dynamic> graphJson;
  final Map<String, dynamic> poisJson;
  final Map<String, dynamic>? graphOverridesJson;

  const _RawCampusDatasetJson({
    required this.boundaryJson,
    required this.buildingsJson,
    required this.graphJson,
    required this.poisJson,
    this.graphOverridesJson,
  });
}

class _ParsedCampusDataset {
  final List<LatLng> boundary;
  final List<CampusBuilding> buildings;
  final Map<String, CampusBuilding> buildingsById;
  final List<CampusNode> nodes;
  final Map<String, CampusNode> nodesById;
  final List<CampusEdge> edges;
  final Map<String, List<CampusEdge>> adjacencyList;
  final List<CampusPoi> allPois;
  final Map<String, CampusPoi> poisById;
  final bool hasCoveredPaths;

  const _ParsedCampusDataset({
    required this.boundary,
    required this.buildings,
    required this.buildingsById,
    required this.nodes,
    required this.nodesById,
    required this.edges,
    required this.adjacencyList,
    required this.allPois,
    required this.poisById,
    required this.hasCoveredPaths,
  });
}

_ParsedCampusDataset _parseDatasetStrings(_RawCampusDatasetStrings raw) {
  final overridesStr = raw.graphOverridesStr;
  return _parseDatasetJson(
    _RawCampusDatasetJson(
      boundaryJson: jsonDecode(raw.boundaryStr) as Map<String, dynamic>,
      buildingsJson: jsonDecode(raw.buildingsStr) as Map<String, dynamic>,
      graphJson: jsonDecode(raw.graphStr) as Map<String, dynamic>,
      poisJson: jsonDecode(raw.poisStr) as Map<String, dynamic>,
      graphOverridesJson: overridesStr != null && overridesStr.trim().isNotEmpty
          ? jsonDecode(overridesStr) as Map<String, dynamic>
          : null,
    ),
  );
}

_ParsedCampusDataset _parseDatasetJson(_RawCampusDatasetJson raw) {
  final boundary = <LatLng>[];
  final boundaryFeatures =
      raw.boundaryJson['features'] as List<dynamic>? ?? [];
  if (boundaryFeatures.isNotEmpty) {
    final feat = boundaryFeatures.first as Map<String, dynamic>;
    final geom = feat['geometry'] as Map<String, dynamic>? ?? {};
    if (geom['type'] == 'Polygon' && geom['coordinates'] is List) {
      final coords = (geom['coordinates'] as List).first as List;
      for (final pt in coords) {
        if (pt is List && pt.length >= 2) {
          final lng = (pt[0] as num).toDouble();
          final lat = (pt[1] as num).toDouble();
          boundary.add(LatLng(lat, lng));
        }
      }
    }
  }

  final allPois = <CampusPoi>[];
  final poisById = <String, CampusPoi>{};
  final indoorsMap = <String, List<IndoorFloor>>{};
  final indoorBuildings = raw.poisJson['buildings'] as List<dynamic>? ?? [];
  for (final b in indoorBuildings) {
    final bMap = b as Map<String, dynamic>;
    final bId = bMap['building_id'] as String;
    final floorsList = bMap['floors'] as List<dynamic>? ?? [];

    final floors = <IndoorFloor>[];
    for (final f in floorsList) {
      final fMap = f as Map<String, dynamic>;
      final floor = IndoorFloor.fromJson(fMap, buildingId: bId);
      floors.add(floor);
      for (final poi in floor.pois) {
        allPois.add(poi);
        poisById[poi.id] = poi;
      }
    }
    indoorsMap[bId] = floors;
  }

  final buildings = <CampusBuilding>[];
  final buildingsById = <String, CampusBuilding>{};
  final buildingFeatures =
      raw.buildingsJson['features'] as List<dynamic>? ?? [];
  for (final f in buildingFeatures) {
    final feat = f as Map<String, dynamic>;
    final props = feat['properties'] as Map<String, dynamic>? ?? {};
    final id = props['id'] as String? ?? '';
    final floors = indoorsMap[id] ?? const <IndoorFloor>[];
    final building = CampusBuilding.fromGeoJsonFeature(feat, floors: floors);
    buildings.add(building);
    buildingsById[building.id] = building;
  }

  final nodes = <CampusNode>[];
  final nodesById = <String, CampusNode>{};
  final adjacencyList = <String, List<CampusEdge>>{};
  final rawNodes = raw.graphJson['nodes'] as List<dynamic>? ?? [];
  for (final n in rawNodes) {
    final node = CampusNode.fromJson(n as Map<String, dynamic>);
    nodes.add(node);
    nodesById[node.id] = node;
    adjacencyList[node.id] = [];
  }

  final overrides = raw.graphOverridesJson;
  final overrideNodes = <CampusNode>[];
  if (overrides != null) {
    final extraNodes = overrides['nodes'] as List<dynamic>? ?? [];
    for (final n in extraNodes) {
      final node = CampusNode.fromJson(n as Map<String, dynamic>);
      if (!nodesById.containsKey(node.id)) {
        nodes.add(node);
        nodesById[node.id] = node;
        adjacencyList[node.id] = [];
        overrideNodes.add(node);
      }
    }
  }

  final edges = <CampusEdge>[];
  final rawEdges = raw.graphJson['edges'] as List<dynamic>? ?? [];
  for (final e in rawEdges) {
    final edge = CampusEdge.fromJson(e as Map<String, dynamic>);
    edges.add(edge);
    adjacencyList.putIfAbsent(edge.source, () => []).add(edge);
  }

  if (overrides != null) {
    final extraEdges = overrides['edges'] as List<dynamic>? ?? [];
    for (final rawEdge in extraEdges) {
      final map = rawEdge as Map<String, dynamic>;
      final edge = CampusEdge.fromJson(map);
      if (nodesById.containsKey(edge.source) &&
          nodesById.containsKey(edge.target)) {
        edges.add(edge);
        adjacencyList.putIfAbsent(edge.source, () => []).add(edge);
        if (map['bidirectional'] == true) {
          final reverse = edge.copyWith(source: edge.target, target: edge.source);
          edges.add(reverse);
          adjacencyList.putIfAbsent(reverse.source, () => []).add(reverse);
        }
      }
    }

    final edgeOverrides = overrides['edge_overrides'] as List<dynamic>? ?? [];
    if (edgeOverrides.isNotEmpty) {
      final patchMap = <(String, String), Map<String, dynamic>>{};
      for (final item in edgeOverrides) {
        final patch = item as Map<String, dynamic>;
        final src = patch['source'] as String?;
        final dst = patch['target'] as String?;
        if (src == null || dst == null) continue;
        patchMap[(src, dst)] = patch;
        if (patch['bidirectional'] == true) {
          patchMap[(dst, src)] = patch;
        }
      }
      for (int i = 0; i < edges.length; i++) {
        final e = edges[i];
        final patch = patchMap[(e.source, e.target)];
        if (patch == null) continue;
        final updated = e.copyWith(
          type: patch['type'] as String? ?? e.type,
          weight: (patch['weight'] as num?)?.toDouble() ?? e.weight,
          hasRamp: patch['has_ramp'] as bool? ?? e.hasRamp,
          isCovered: patch['is_covered'] as bool? ?? e.isCovered,
          isWalkable: patch['walkable'] as bool? ?? e.isWalkable,
        );
        edges[i] = updated;
        final list = adjacencyList[e.source];
        if (list != null) {
          final idx = list.indexOf(e);
          if (idx >= 0) list[idx] = updated;
        }
      }
    }

    // Re-bind building entrances using explicit entrance_overrides or closer
    // walkable override nodes so routes terminate at real campus walkways.
    final explicitEntranceNodes = <String, String>{};
    final rawEntranceOverrides = overrides['entrance_overrides'];
    if (rawEntranceOverrides is Map) {
      for (final entry in rawEntranceOverrides.entries) {
        final key = entry.key.toString();
        final value = entry.value?.toString();
        if (value != null && nodesById.containsKey(value)) {
          explicitEntranceNodes[key] = value;
        }
      }
    } else if (rawEntranceOverrides is List) {
      for (final item in rawEntranceOverrides) {
        if (item is Map<String, dynamic>) {
          final entId = item['entrance_id'] as String?;
          final nodeId = item['nearest_node_id'] as String?;
          if (entId != null && nodeId != null && nodesById.containsKey(nodeId)) {
            explicitEntranceNodes[entId] = nodeId;
          }
        }
      }
    }

    final walkableOverrideNodes = overrideNodes.where((node) {
      final outEdges = adjacencyList[node.id];
      return outEdges != null && outEdges.any((e) => e.isWalkable);
    }).toList(growable: false);

    if (explicitEntranceNodes.isNotEmpty || walkableOverrideNodes.isNotEmpty) {
      for (int i = 0; i < buildings.length; i++) {
        final b = buildings[i];
        if (b.entrances.isEmpty) continue;
        bool changed = false;
        final updatedEntrances = <BuildingEntrance>[];
        for (final ent in b.entrances) {
          final explicitNodeId = explicitEntranceNodes[ent.id];
          if (explicitNodeId != null) {
            if (explicitNodeId != ent.nearestNodeId) {
              updatedEntrances.add(ent.copyWith(nearestNodeId: explicitNodeId));
              changed = true;
            } else {
              updatedEntrances.add(ent);
            }
            continue;
          }

          final currentNode =
              ent.nearestNodeId != null ? nodesById[ent.nearestNodeId!] : null;
          final currentDist = currentNode != null
              ? DistanceCalculator.haversineDistance(
                  ent.location,
                  currentNode.location,
                )
              : double.infinity;

          CampusNode? bestNode;
          double bestDist = currentDist - 1.0;
          for (final candidate in walkableOverrideNodes) {
            final d = DistanceCalculator.haversineDistance(
              ent.location,
              candidate.location,
            );
            if (d < bestDist) {
              bestDist = d;
              bestNode = candidate;
            }
          }

          if (bestNode != null && bestNode.id != ent.nearestNodeId) {
            updatedEntrances.add(ent.copyWith(nearestNodeId: bestNode.id));
            changed = true;
          } else {
            updatedEntrances.add(ent);
          }
        }
        if (changed) {
          final updatedBuilding = b.copyWith(entrances: updatedEntrances);
          buildings[i] = updatedBuilding;
          buildingsById[updatedBuilding.id] = updatedBuilding;
        }
      }
    }
  }

  final hasCovered = edges.any((edge) => edge.hasRoofCover && edge.isWalkable);

  return _ParsedCampusDataset(
    boundary: boundary,
    buildings: buildings,
    buildingsById: buildingsById,
    nodes: nodes,
    nodesById: nodesById,
    edges: edges,
    adjacencyList: adjacencyList,
    allPois: allPois,
    poisById: poisById,
    hasCoveredPaths: hasCovered,
  );
}

class CampusDataRepository {
  final List<LatLng> boundary = [];
  final List<CampusBuilding> buildings = [];
  final Map<String, CampusBuilding> buildingsById = {};
  final List<CampusNode> nodes = [];
  final Map<String, CampusNode> nodesById = {};
  final List<CampusEdge> edges = [];
  final Map<String, List<CampusEdge>> adjacencyList = {};
  final List<CampusPoi> allPois = [];
  final Map<String, CampusPoi> poisById = {};

  bool _isLoaded = false;
  bool _hasCoveredPaths = false;
  bool get isLoaded => _isLoaded;
  bool get hasCoveredPaths => _hasCoveredPaths;

  /// Carga los activos cartográficos en paralelo y los decodifica fuera del
  /// hilo principal mediante [compute] cuando [useIsolate] es `true`.
  Future<void> loadFromAssets({
    AssetBundle? bundle,
    String boundaryAsset = 'assets/geojson/usac_boundary.geojson',
    String buildingsAsset = 'assets/geojson/usac_buildings.geojson',
    String graphAsset = 'assets/graph/campus_graph.json',
    String? graphOverridesAsset = 'assets/graph/campus_graph_overrides.json',
    String poisAsset = 'assets/pois/usac_pois_and_indoors.json',
    String packagePrefix = 'packages/usac_campus_map/',
    bool useIsolate = true,
  }) async {
    final effectiveBundle = bundle ?? rootBundle;

    final rawStrings = await Future.wait([
      _loadAssetString(effectiveBundle, boundaryAsset, packagePrefix),
      _loadAssetString(effectiveBundle, buildingsAsset, packagePrefix),
      _loadAssetString(effectiveBundle, graphAsset, packagePrefix),
      _loadAssetString(effectiveBundle, poisAsset, packagePrefix),
      _loadOptionalAssetString(
        effectiveBundle,
        graphOverridesAsset,
        packagePrefix,
      ),
    ]);

    await loadFromJsonStringsAsync(
      boundaryStr: rawStrings[0]!,
      buildingsStr: rawStrings[1]!,
      graphStr: rawStrings[2]!,
      poisStr: rawStrings[3]!,
      graphOverridesStr: rawStrings[4],
      useIsolate: useIsolate,
    );
  }

  /// Decodifica e indexa los 4 documentos JSON crudos en segundo plano
  /// (usando `compute` cuando [useIsolate] es `true`).
  Future<void> loadFromJsonStringsAsync({
    required String boundaryStr,
    required String buildingsStr,
    required String graphStr,
    required String poisStr,
    String? graphOverridesStr,
    bool useIsolate = true,
  }) async {
    final raw = _RawCampusDatasetStrings(
      boundaryStr: boundaryStr,
      buildingsStr: buildingsStr,
      graphStr: graphStr,
      poisStr: poisStr,
      graphOverridesStr: graphOverridesStr,
    );

    final parsed = useIsolate
        ? await compute(_parseDatasetStrings, raw)
        : _parseDatasetStrings(raw);
    _applyParsedDataset(parsed);
  }

  Future<String?> _loadOptionalAssetString(
    AssetBundle bundle,
    String? assetPath,
    String packagePrefix,
  ) async {
    if (assetPath == null || assetPath.isEmpty) return null;
    try {
      return await _loadAssetString(bundle, assetPath, packagePrefix);
    } catch (_) {
      return null;
    }
  }

  Future<String> _loadAssetString(
    AssetBundle bundle,
    String assetPath,
    String packagePrefix,
  ) async {
    try {
      return await bundle.loadString('$packagePrefix$assetPath');
    } catch (_) {
      return await bundle.loadString(assetPath);
    }
  }

  void loadFromJson({
    required Map<String, dynamic> boundaryJson,
    required Map<String, dynamic> buildingsJson,
    required Map<String, dynamic> graphJson,
    required Map<String, dynamic> poisJson,
    Map<String, dynamic>? graphOverridesJson,
  }) {
    final parsed = _parseDatasetJson(
      _RawCampusDatasetJson(
        boundaryJson: boundaryJson,
        buildingsJson: buildingsJson,
        graphJson: graphJson,
        poisJson: poisJson,
        graphOverridesJson: graphOverridesJson,
      ),
    );
    _applyParsedDataset(parsed);
  }

  void _applyParsedDataset(_ParsedCampusDataset parsed) {
    _clear();
    boundary.addAll(parsed.boundary);
    buildings.addAll(parsed.buildings);
    buildingsById.addAll(parsed.buildingsById);
    nodes.addAll(parsed.nodes);
    nodesById.addAll(parsed.nodesById);
    edges.addAll(parsed.edges);
    adjacencyList.addAll(parsed.adjacencyList);
    allPois.addAll(parsed.allPois);
    poisById.addAll(parsed.poisById);
    _hasCoveredPaths = parsed.hasCoveredPaths;
    _isLoaded = true;
  }

  void _clear() {
    boundary.clear();
    buildings.clear();
    buildingsById.clear();
    nodes.clear();
    nodesById.clear();
    edges.clear();
    adjacencyList.clear();
    allPois.clear();
    poisById.clear();
    _hasCoveredPaths = false;
  }
}
