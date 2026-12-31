import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:usac_campus_map/usac_campus_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('experimental GPX graph adds valid pedestrian connections', () {
    final boundaryJson = _readJson('../assets/geojson/usac_boundary.geojson');
    final buildingsJson = _readJson('../assets/geojson/usac_buildings.geojson');
    final graphJson = _readJson('../assets/graph/campus_graph.json');
    final overridesJson =
        _readJson('../assets/graph/campus_graph_overrides.json');
    final poisJson = _readJson('../assets/pois/usac_pois_and_indoors.json');
    final gpxTestGraph = _readJson('assets/graph/campus_gpx_test_graph.json');

    final repository = CampusDataRepository()
      ..loadFromJson(
        boundaryJson: boundaryJson,
        buildingsJson: buildingsJson,
        graphJson: graphJson,
        poisJson: poisJson,
        graphOverridesJson: overridesJson,
      );

    final baseRouteEngine = RouteEngine(repository: repository);
    final baselineRoute = baseRouteEngine.findRouteBetweenBuildings(
      originBuildingId: 't-3',
      destinationBuildingId: 's-12',
      mode: NavigationMode.pedestrian,
    );
    expect(baselineRoute, isNotNull);

    final testNodes = (gpxTestGraph['nodes'] as List)
        .cast<Map<String, dynamic>>()
        .where((node) => (node['id'] as String).startsWith('gpx_'))
        .toList(growable: false);
    final testEdges = (gpxTestGraph['edges'] as List)
        .cast<Map<String, dynamic>>()
        .toList(growable: false);

    final testGraphJson = <String, dynamic>{
      'nodes': testNodes,
      'edges': testEdges,
    };
    final combinedGraph = <String, dynamic>{
      'nodes': [
        ...(graphJson['nodes'] as List),
        ...testNodes,
      ],
      'edges': [
        ...(graphJson['edges'] as List),
        ...testEdges,
      ],
    };
    final combinedRepository = CampusDataRepository()
      ..loadFromJson(
        boundaryJson: boundaryJson,
        buildingsJson: buildingsJson,
        graphJson: combinedGraph,
        poisJson: poisJson,
        graphOverridesJson: overridesJson,
      );

    expect(testGraphJson['nodes'], isNotEmpty);
    expect(testEdges, isNotEmpty);
    final productionGpxNodeIds = (graphJson['nodes'] as List)
        .cast<Map<String, dynamic>>()
        .where((node) => (node['id'] as String).startsWith('gpx_'))
        .map((node) => node['id'] as String)
        .toSet();
    final productionGpxEdges = (graphJson['edges'] as List)
        .cast<Map<String, dynamic>>()
        .where((edge) =>
            (edge['source'] as String).startsWith('gpx_') &&
            (edge['target'] as String).startsWith('gpx_'))
        .toList(growable: false);
    expect(productionGpxNodeIds, hasLength(testNodes.length));
    expect(
        productionGpxNodeIds, containsAll(testNodes.map((node) => node['id'])));
    expect(productionGpxEdges, hasLength(testEdges.length));
    expect(
      gpxTestGraph['report'],
      everyElement(predicate<Map<String, dynamic>>(
        (entry) => entry['status'] == 'added_to_test_graph',
      )),
    );

    for (final edge in testEdges) {
      expect(combinedRepository.nodesById.containsKey(edge['source']), isTrue);
      expect(combinedRepository.nodesById.containsKey(edge['target']), isTrue);
      expect(edge['type'], 'walkway');
      expect((edge['weight'] as num).toDouble(), greaterThan(0));
      expect((edge['weight'] as num).toDouble(), lessThanOrEqualTo(50));
    }

    final routeEngine = RouteEngine(repository: combinedRepository);
    final startIds = <String>{};
    final targetIds = <String>{};
    for (final edge in testEdges) {
      startIds.add(edge['source'] as String);
      targetIds.add(edge['target'] as String);
    }

    var routesFound = 0;
    for (final startId in startIds.take(12)) {
      for (final targetId in targetIds.take(12)) {
        if (startId == targetId) continue;
        final start = combinedRepository.nodesById[startId]!;
        final route = routeEngine.findRoute(
          origin: start.location,
          destinationId: targetId,
          mode: NavigationMode.pedestrian,
        );
        if (route != null) routesFound++;
      }
    }
    expect(routesFound, greaterThan(0));

    expect(
      baseRouteEngine.findRouteBetweenBuildings(
        originBuildingId: 't-3',
        destinationBuildingId: 's-12',
        mode: NavigationMode.pedestrian,
      ),
      isNotNull,
    );
  });
}

Map<String, dynamic> _readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
