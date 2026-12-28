import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' hide DistanceCalculator;
import 'package:usac_campus_map/usac_campus_map.dart';

void main() {
  group('PriorityQueue tests', () {
    test('enqueues and dequeues elements in ascending priority order', () {
      final pq = PriorityQueue<String>();
      expect(pq.isEmpty, isTrue);

      pq.enqueue('C', 30.0);
      pq.enqueue('A', 10.0);
      pq.enqueue('B', 20.0);
      pq.enqueue('Z', 5.0);

      expect(pq.length, equals(4));
      expect(pq.peek(), equals('Z'));
      expect(pq.dequeue(), equals('Z'));
      expect(pq.dequeue(), equals('A'));
      expect(pq.dequeue(), equals('B'));
      expect(pq.dequeue(), equals('C'));
      expect(pq.isEmpty, isTrue);
    });

    test('throws StateError when dequeueing or peeking on empty queue', () {
      final pq = PriorityQueue<int>();
      expect(() => pq.dequeue(), throwsStateError);
      expect(() => pq.peek(), throwsStateError);
    });
  });

  group('DistanceCalculator tests', () {
    test('haversineDistance calculates accurate distances in meters', () {
      const p1 = LatLng(14.587500, -90.551845);
      const p2 = LatLng(14.587500, -90.551845);
      expect(DistanceCalculator.haversineDistance(p1, p2), equals(0.0));

      const p3 = LatLng(14.588500, -90.551845);
      final dist = DistanceCalculator.haversineDistance(p1, p3);
      expect(dist, greaterThan(100.0));
      expect(dist, lessThan(125.0));
    });

    test('calculateBearing returns valid angles 0..360', () {
      const p1 = LatLng(14.580000, -90.550000);
      const pNorth = LatLng(14.590000, -90.550000);
      final bearing = DistanceCalculator.calculateBearing(p1, pNorth);
      expect(bearing, closeTo(0.0, 1.0));
    });

    test('isPointInPolygon detects inside and outside points', () {
      final square = [
        const LatLng(14.0, -90.0),
        const LatLng(14.0, -89.0),
        const LatLng(13.0, -89.0),
        const LatLng(13.0, -90.0),
      ];

      expect(DistanceCalculator.isPointInPolygon(const LatLng(13.5, -89.5), square), isTrue);
      expect(DistanceCalculator.isPointInPolygon(const LatLng(15.0, -89.5), square), isFalse);
    });
  });

  group('SnapToPath tests', () {
    test('snaps coordinate within 10m to path segment', () {
      const segStart = LatLng(14.587000, -90.550000);
      const segEnd = LatLng(14.587000, -90.551000);
      const segment = PathSegment(start: segStart, end: segEnd);

      const nearbyGps = LatLng(14.587030, -90.550500);
      final result = SnapToPath.snapPoint(nearbyGps, [segment]);

      expect(result.isSnapped, isTrue);
      expect(result.distanceMeters, lessThan(10.0));
      expect(result.point.latitude, closeTo(14.587000, 0.00001));
    });

    test('does not snap if point is beyond maxRadiusMeters', () {
      const segStart = LatLng(14.587000, -90.550000);
      const segEnd = LatLng(14.587000, -90.551000);
      const segment = PathSegment(start: segStart, end: segEnd);

      const farGps = LatLng(14.589000, -90.550500);
      final result = SnapToPath.snapPoint(farGps, [segment]);

      expect(result.isSnapped, isFalse);
      expect(result.point, equals(farGps));
    });
  });

  group('AStar routing tests', () {
    test('calculates shortest path and respects navigation modes', () {
      final nodes = {
        'n1': const CampusNode(id: 'n1', location: LatLng(14.5870, -90.5530)),
        'n2': const CampusNode(id: 'n2', location: LatLng(14.5872, -90.5530)),
        'n3': const CampusNode(id: 'n3', location: LatLng(14.5874, -90.5530)),
        'n4': const CampusNode(id: 'n4', location: LatLng(14.5872, -90.5528)),
      };

      final edges = {
        'n1': [
          const CampusEdge(source: 'n1', target: 'n2', weight: 20.0, type: 'stairs'),
          const CampusEdge(source: 'n1', target: 'n4', weight: 25.0, type: 'covered'),
        ],
        'n2': [
          const CampusEdge(source: 'n2', target: 'n3', weight: 20.0, type: 'walkway'),
        ],
        'n4': [
          const CampusEdge(source: 'n4', target: 'n3', weight: 25.0, type: 'covered'),
        ],
      };

      final aStar = AStar(nodes: nodes, adjacencyList: edges);

      final pedRoute = aStar.findShortestPath(
        startNodeId: 'n1',
        targetNodeIds: {'n3'},
        mode: NavigationMode.pedestrian,
      );
      expect(pedRoute, isNotNull);
      expect(pedRoute!.nodes.first.id, equals('n1'));
      expect(pedRoute.nodes.last.id, equals('n3'));

      final accRoute = aStar.findShortestPath(
        startNodeId: 'n1',
        targetNodeIds: {'n3'},
        mode: NavigationMode.accessible,
      );
      expect(accRoute, isNotNull);
      expect(accRoute!.edges.any((e) => e.type == 'stairs'), isFalse);
      expect(accRoute.nodes.map((n) => n.id).toList(), equals(['n1', 'n4', 'n3']));

      final covRoute = aStar.findShortestPath(
        startNodeId: 'n1',
        targetNodeIds: {'n3'},
        mode: NavigationMode.covered,
      );
      expect(covRoute, isNotNull);
      expect(covRoute!.nodes.map((n) => n.id).toList(), equals(['n1', 'n4', 'n3']));
    });
  });

  group('SpatialGridIndex and RouteEngine spatial equivalence tests', () {
    test('indexes points and segments and handles corner queries accurately',
        () {
      final index = SpatialGridIndex<String>(cellSizeDegrees: 0.0005);
      index.insertPoint(const LatLng(14.5860, -90.5520), 'p1');
      index.insertPoint(const LatLng(14.5872, -90.5535), 'p2');
      index.insertPoint(const LatLng(14.5900, -90.5450), 'p3');

      expect(index.itemCount, equals(3));

      final nearby = index.queryRadius(const LatLng(14.5861, -90.5521), 50.0);
      expect(nearby, contains('p1'));
      expect(nearby, isNot(contains('p3')));

      final nearestFar = index.findNearest(
        target: const LatLng(14.6200, -90.5200),
        distanceOf: (id) {
          final loc = switch (id) {
            'p1' => const LatLng(14.5860, -90.5520),
            'p2' => const LatLng(14.5872, -90.5535),
            _ => const LatLng(14.5900, -90.5450),
          };
          return DistanceCalculator.haversineDistance(
            const LatLng(14.6200, -90.5200),
            loc,
          );
        },
      );
      expect(nearestFar, equals('p3'));

      final segIndex = SpatialGridIndex<String>(cellSizeDegrees: 0.0005);
      segIndex.insertSegment(
        const LatLng(14.5850, -90.5540),
        const LatLng(14.5880, -90.5500),
        'diag',
      );
      final midHit =
          segIndex.queryRadius(const LatLng(14.5865, -90.5520), 20.0);
      expect(midHit, contains('diag'));
    });

    test('RouteEngine snapCoordinate matches linear scan on real campus graph',
        () {
      final repository = CampusDataRepository();
      repository.loadFromJson(
        boundaryJson: jsonDecode(
          File('assets/geojson/usac_boundary.geojson').readAsStringSync(),
        ) as Map<String, dynamic>,
        buildingsJson: jsonDecode(
          File('assets/geojson/usac_buildings.geojson').readAsStringSync(),
        ) as Map<String, dynamic>,
        graphJson: jsonDecode(
          File('assets/graph/campus_graph.json').readAsStringSync(),
        ) as Map<String, dynamic>,
        poisJson: jsonDecode(
          File('assets/pois/usac_pois_and_indoors.json').readAsStringSync(),
        ) as Map<String, dynamic>,
      );

      final engine = RouteEngine(repository: repository);
      final allSegments = repository.edges
          .map((e) {
            final s = repository.nodesById[e.source];
            final t = repository.nodesById[e.target];
            if (s == null || t == null) return null;
            return PathSegment(start: s.location, end: t.location, edge: e);
          })
          .whereType<PathSegment>()
          .toList();

      final probePoints = [
        const LatLng(14.5877, -90.5532),
        const LatLng(14.5865, -90.5515),
        const LatLng(14.5840, -90.5540),
        const LatLng(14.5950, -90.5600),
      ];

      for (final p in probePoints) {
        final spatialSnap = engine.snapCoordinate(p, maxRadiusMeters: 20.0);
        final linearSnap = SnapToPath.snapPoint(
          p,
          allSegments,
          maxRadiusMeters: 20.0,
        );
        expect(spatialSnap.isSnapped, equals(linearSnap.isSnapped));
        expect(
          spatialSnap.distanceMeters,
          closeTo(linearSnap.distanceMeters, 1e-6),
        );
      }
    });

    test(
        'AStar supports stairs with ramps in accessible mode, covered edges, and non-walkable blocks',
        () {
      const n1 = CampusNode(id: 'n1', location: LatLng(14.5860, -90.5520));
      const n2 = CampusNode(id: 'n2', location: LatLng(14.5864, -90.5520));
      const n3 = CampusNode(id: 'n3', location: LatLng(14.5868, -90.5520));

      final nodes = {'n1': n1, 'n2': n2, 'n3': n3};
      final adj = {
        'n1': const [
          CampusEdge(
            source: 'n1',
            target: 'n2',
            weight: 44.0,
            type: 'stairs',
            hasRamp: true,
          ),
        ],
        'n2': const [
          CampusEdge(
            source: 'n2',
            target: 'n3',
            weight: 44.0,
            type: 'corridor',
            isCovered: true,
          ),
        ],
        'n3': const <CampusEdge>[],
      };

      final aStar = AStar(nodes: nodes, adjacencyList: adj);
      final accRoute = aStar.findShortestPath(
        startNodeId: 'n1',
        targetNodeIds: const {'n3'},
        mode: NavigationMode.accessible,
      );
      expect(accRoute, isNotNull);
      expect(accRoute!.hasStairs, isFalse);
      expect(accRoute.steps.first.instruction, equals('Use la rampa'));

      // Without ramp, accessible mode is blocked
      final adjNoRamp = {
        'n1': const [
          CampusEdge(
            source: 'n1',
            target: 'n2',
            weight: 44.0,
            type: 'stairs',
            hasRamp: false,
          ),
        ],
        'n2': adj['n2']!,
        'n3': const <CampusEdge>[],
      };
      final blocked = AStar(nodes: nodes, adjacencyList: adjNoRamp)
          .findShortestPath(
        startNodeId: 'n1',
        targetNodeIds: const {'n3'},
        mode: NavigationMode.accessible,
      );
      expect(blocked, isNull);

      // Non-walkable edge blocks pedestrian mode
      final adjClosed = {
        'n1': const [
          CampusEdge(
            source: 'n1',
            target: 'n2',
            weight: 44.0,
            type: 'garden_path',
            isWalkable: false,
          ),
        ],
        'n2': adj['n2']!,
        'n3': const <CampusEdge>[],
      };
      final closedRoute = AStar(nodes: nodes, adjacencyList: adjClosed)
          .findShortestPath(
        startNodeId: 'n1',
        targetNodeIds: const {'n3'},
        mode: NavigationMode.pedestrian,
      );
      expect(closedRoute, isNull);
    });

    test('RouteEngine caps synthetic _origin connector for off-campus coordinates (>250m)', () {
      final repo = CampusDataRepository()
        ..loadFromJson(
          boundaryJson: {'type': 'FeatureCollection', 'features': []},
          buildingsJson: {
            'type': 'FeatureCollection',
            'features': [
              {
                'type': 'Feature',
                'properties': {
                  'id': 'b1',
                  'name': 'Edificio B1',
                  'code': 'B1',
                  'category': 'faculty',
                  'floors_count': 1,
                  'entrances': [
                    {
                      'id': 'b1-e0',
                      'name': 'Principal',
                      'lat': 14.5875,
                      'lng': -90.5530,
                      'nearest_node_id': 'n2',
                    },
                  ],
                },
                'geometry': {
                  'type': 'Polygon',
                  'coordinates': [
                    [
                      [-90.5532, 14.5877],
                      [-90.5528, 14.5877],
                      [-90.5528, 14.5873],
                      [-90.5532, 14.5873],
                      [-90.5532, 14.5877],
                    ]
                  ],
                },
              },
            ],
          },
          graphJson: {
            'nodes': [
              {'id': 'n1', 'lat': 14.5868, 'lng': -90.5518},
              {'id': 'n2', 'lat': 14.5875, 'lng': -90.5530},
            ],
            'edges': [
              {
                'source': 'n1',
                'target': 'n2',
                'weight': 150.0,
                'type': 'walkway',
              },
            ],
          },
          poisJson: {'buildings': []},
        );

      final engine = RouteEngine(repository: repo);
      final route = engine.findRoute(
        origin: const LatLng(14.6349, -90.5069), // ~6.8 km outside campus
        destinationId: 'b1',
      );

      expect(route, isNotNull);
      expect(route!.nodes.first.id, isNot(equals('_origin')));
      expect(route.totalDistance, lessThan(200.0));
    });
  });
}
