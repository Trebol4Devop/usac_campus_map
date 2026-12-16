import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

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

  const _RawCampusDatasetStrings({
    required this.boundaryStr,
    required this.buildingsStr,
    required this.graphStr,
    required this.poisStr,
  });
}

class _RawCampusDatasetJson {
  final Map<String, dynamic> boundaryJson;
  final Map<String, dynamic> buildingsJson;
  final Map<String, dynamic> graphJson;
  final Map<String, dynamic> poisJson;

  const _RawCampusDatasetJson({
    required this.boundaryJson,
    required this.buildingsJson,
    required this.graphJson,
    required this.poisJson,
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
  return _parseDatasetJson(
    _RawCampusDatasetJson(
      boundaryJson: jsonDecode(raw.boundaryStr) as Map<String, dynamic>,
      buildingsJson: jsonDecode(raw.buildingsStr) as Map<String, dynamic>,
      graphJson: jsonDecode(raw.graphStr) as Map<String, dynamic>,
      poisJson: jsonDecode(raw.poisStr) as Map<String, dynamic>,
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

  final edges = <CampusEdge>[];
  final rawEdges = raw.graphJson['edges'] as List<dynamic>? ?? [];
  var hasCovered = false;
  for (final e in rawEdges) {
    final edge = CampusEdge.fromJson(e as Map<String, dynamic>);
    edges.add(edge);
    adjacencyList.putIfAbsent(edge.source, () => []).add(edge);
    if (edge.type == 'covered') {
      hasCovered = true;
    }
  }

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
    ]);

    await loadFromJsonStringsAsync(
      boundaryStr: rawStrings[0],
      buildingsStr: rawStrings[1],
      graphStr: rawStrings[2],
      poisStr: rawStrings[3],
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
    bool useIsolate = true,
  }) async {
    final raw = _RawCampusDatasetStrings(
      boundaryStr: boundaryStr,
      buildingsStr: buildingsStr,
      graphStr: graphStr,
      poisStr: poisStr,
    );

    final parsed = useIsolate
        ? await compute(_parseDatasetStrings, raw)
        : _parseDatasetStrings(raw);
    _applyParsedDataset(parsed);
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
  }) {
    final parsed = _parseDatasetJson(
      _RawCampusDatasetJson(
        boundaryJson: boundaryJson,
        buildingsJson: buildingsJson,
        graphJson: graphJson,
        poisJson: poisJson,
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
