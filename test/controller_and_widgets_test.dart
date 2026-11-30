import 'package:flutter/material.dart' hide NavigationMode;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' hide DistanceCalculator;
import 'package:usac_campus_map/usac_campus_map.dart';

void main() {
  late CampusDataRepository repository;

  setUp(() {
    repository = CampusDataRepository();
    repository.loadFromJson(
      boundaryJson: {
        'type': 'FeatureCollection',
        'features': [
          {
            'type': 'Feature',
            'geometry': {
              'type': 'Polygon',
              'coordinates': [
                [
                  [-90.556, 14.576],
                  [-90.544, 14.576],
                  [-90.544, 14.591],
                  [-90.556, 14.591],
                  [-90.556, 14.576],
                ]
              ]
            }
          }
        ]
      },
      buildingsJson: {
        'type': 'FeatureCollection',
        'features': [
          {
            'type': 'Feature',
            'properties': {
              'id': 't-3',
              'name': 'Edificio T-3',
              'code': 'T-3',
              'category': 'faculty',
              'floors_count': 4,
              'entrances': [
                {
                  'id': 'e1',
                  'name': 'Puerta 1',
                  'lat': 14.5877,
                  'lng': -90.5532,
                  'nearest_node_id': 'n1',
                }
              ]
            },
            'geometry': {
              'type': 'Polygon',
              'coordinates': [
                [
                  [-90.5535, 14.5879],
                  [-90.5529, 14.5879],
                  [-90.5529, 14.5876],
                  [-90.5535, 14.5876],
                  [-90.5535, 14.5879],
                ]
              ]
            }
          },
          {
            'type': 'Feature',
            'properties': {
              'id': 'biblio',
              'name': 'Biblioteca Central',
              'code': 'BIBLIO',
              'category': 'library',
              'floors_count': 3,
              'entrances': [
                {
                  'id': 'e2',
                  'name': 'Puerta Norte',
                  'lat': 14.5870,
                  'lng': -90.5519,
                  'nearest_node_id': 'n2',
                }
              ]
            },
            'geometry': {
              'type': 'Polygon',
              'coordinates': [
                [
                  [-90.5521, 14.5871],
                  [-90.5516, 14.5871],
                  [-90.5516, 14.5866],
                  [-90.5521, 14.5866],
                  [-90.5521, 14.5871],
                ]
              ]
            }
          }
        ]
      },
      graphJson: {
        'nodes': [
          {'id': 'n1', 'lat': 14.5877, 'lng': -90.5532},
          {'id': 'n2', 'lat': 14.5870, 'lng': -90.5519},
        ],
        'edges': [
          {'source': 'n1', 'target': 'n2', 'weight': 100.0, 'type': 'walkway'},
          {'source': 'n2', 'target': 'n1', 'weight': 100.0, 'type': 'walkway'},
        ]
      },
      poisJson: {
        'buildings': [
          {
            'building_id': 't-3',
            'floors': [
              {
                'level': 1,
                'name': 'Nivel 1',
                'pois': [
                  {
                    'id': 'p1',
                    'name': 'Cajero 5B',
                    'code': '5B',
                    'floor_level': 1,
                    'category': 'cajeros',
                  }
                ]
              }
            ]
          }
        ]
      },
    );
  });

  group('UsacCampusMapController tests', () {
    test('manages route, selection, and floor state correctly', () {
      final controller = UsacCampusMapController(repository: repository);
      expect(controller.buildings.length, equals(2));

      controller.selectBuilding('t-3');
      expect(controller.selectedBuilding?.id, equals('t-3'));
      expect(controller.selectedFloor, equals(1));

      controller.selectFloor(3);
      expect(controller.selectedFloor, equals(3));

      final route = controller.findRoute(
        origin: const LatLng(14.5877, -90.5532),
        destinationId: 'biblio',
        mode: NavigationMode.pedestrian,
      );
      expect(route, isNotNull);
      expect(controller.currentRoute, equals(route));

      controller.clearRoute();
      expect(controller.currentRoute, isNull);

      expect(controller.mapLayer, equals(CampusMapLayerType.hybrid));
      expect(controller.showBuildingPolygons, isTrue);

      controller.setMapLayer(CampusMapLayerType.satellite);
      expect(controller.mapLayer, equals(CampusMapLayerType.satellite));

      controller.toggleBuildingPolygons();
      expect(controller.showBuildingPolygons, isFalse);

      expect(controller.hasCoveredPaths, isFalse);
      expect(controller.canPrecacheLayer(CampusMapLayerType.hybrid), isFalse);

      controller.setTileSources(
        CampusTileSourcesConfig.selfHosted(
          streetsUrlTemplate: 'https://tiles.example.com/s/{z}/{x}/{y}.png',
          hybridUrlTemplate: 'https://tiles.example.com/h/{z}/{x}/{y}.png',
          allowBulkPrecache: true,
        ),
      );
      expect(controller.canPrecacheLayer(CampusMapLayerType.hybrid), isTrue);

      controller.dispose();
    });
  });

  group('Presentation widgets tests', () {
    testWidgets('FloorSelector renders levels and responds to taps', (tester) async {
      int selected = 1;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return FloorSelector(
                  floorsCount: 4,
                  selectedFloor: selected,
                  onFloorSelected: (level) {
                    setState(() => selected = level);
                  },
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);

      await tester.tap(find.text('3'));
      await tester.pumpAndSettle();
      expect(selected, equals(3));
    });

    testWidgets('TurnByTurnBanner displays route information and triggers close', (tester) async {
      bool closed = false;
      const testRoute = CampusRoute(
        points: [LatLng(14.587, -90.553), LatLng(14.588, -90.553)],
        nodes: [
          CampusNode(id: '1', location: LatLng(14.587, -90.553)),
          CampusNode(id: '2', location: LatLng(14.588, -90.553)),
        ],
        edges: [
          CampusEdge(source: '1', target: '2', weight: 110.0, type: 'walkway'),
        ],
        totalDistance: 110.0,
        estimatedTimeMinutes: 2.0,
        mode: NavigationMode.pedestrian,
        steps: [
          RouteStep(
            instruction: 'Camine hacia el norte',
            distance: 110.0,
            type: 'walkway',
            location: LatLng(14.587, -90.553),
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TurnByTurnBanner(
              route: testRoute,
              onClose: () => closed = true,
            ),
          ),
        ),
      );

      expect(find.text('Camine hacia el norte'), findsOneWidget);
      expect(find.text('110 m'), findsOneWidget);
      expect(find.text('~2 min'), findsOneWidget);

      await tester.tap(find.byTooltip('Cerrar navegación'));
      expect(closed, isTrue);
    });

    testWidgets('PoiDetailSheet displays information and triggers navigation', (tester) async {
      NavigationMode? chosenMode;
      final building = repository.buildings.first;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PoiDetailSheet(
              building: building,
              currentFloor: 1,
              onNavigate: (mode) => chosenMode = mode,
            ),
          ),
        ),
      );

      expect(find.text('Edificio T-3'), findsOneWidget);
      expect(find.text('Cómo llegar / Trazar Ruta'), findsOneWidget);

      await tester.tap(find.text('Cómo llegar / Trazar Ruta'));
      expect(chosenMode, equals(NavigationMode.pedestrian));

      await tester.tap(find.byTooltip('Ruta Techada (Lluvia)'));
      expect(chosenMode, equals(NavigationMode.covered));
    });

    testWidgets('UsacCampusMap mounts properly with controller', (tester) async {
      final controller = UsacCampusMapController(repository: repository);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(
              controller: controller,
            ),
          ),
        ),
      );

      expect(find.byType(UsacCampusMap), findsOneWidget);
      expect(find.byType(FlutterMap), findsOneWidget);

      controller.dispose();
    });

    testWidgets(
        'UsacCampusMap mobile-first sheet, category filter, and active route on 360px screen',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = UsacCampusMapController(repository: repository);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pump();

      // Sheet header and category chips visible; clear button and mode selector hidden initially
      expect(find.text('Explorar Campus'), findsOneWidget);
      expect(find.text('Facultades'), findsOneWidget);
      expect(find.text('Cafeterías'), findsOneWidget);
      expect(find.byTooltip('Limpiar selección y filtros'), findsNothing);
      expect(find.byTooltip('A pie'), findsNothing);
      expect(find.byTooltip('En vehículo'), findsNothing);

      // Tap Facultades category chip -> filters to Edificio T-3 (1 match) and shows clear button
      await tester.tap(find.text('Facultades').last);
      await tester.pump();

      expect(find.text('Facultades'), findsNWidgets(2));
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Edificio T-3'), findsOneWidget);
      expect(find.byTooltip('Limpiar selección y filtros'), findsOneWidget);

      // Tap clear button -> restores Explorar Campus and hides clear button
      await tester.tap(find.byTooltip('Limpiar selección y filtros'));
      await tester.pump();
      expect(find.text('Explorar Campus'), findsOneWidget);
      expect(find.byTooltip('Limpiar selección y filtros'), findsNothing);

      // Start route -> hides exploration sheet and shows ActiveRouteSummaryCard, TurnByTurnBanner, and mode selector
      final t3 = repository.buildingsById['t-3']!;
      final biblio = repository.buildingsById['biblio']!;
      controller.startRouteBetweenBuildings(origin: t3, destination: biblio);
      await tester.pump();

      expect(find.byType(TurnByTurnBanner), findsOneWidget);
      expect(find.byType(ActiveRouteSummaryCard), findsOneWidget);
      expect(find.text('Finalizar'), findsOneWidget);
      expect(find.text('Explorar Campus'), findsNothing);
      expect(find.byTooltip('A pie'), findsOneWidget);
      expect(
        find.byTooltip('Ruta techada (sin tramos techados en este mapa)'),
        findsOneWidget,
      );
      expect(find.byTooltip('Ruta accesible'), findsOneWidget);
      expect(find.byTooltip('En vehículo'), findsOneWidget);

      await tester.tap(
        find.byTooltip('Ruta techada (sin tramos techados en este mapa)'),
      );
      await tester.pump();
      expect(controller.navigationMode, equals(NavigationMode.pedestrian));

      await tester.tap(find.byTooltip('En vehículo'));
      await tester.pump();
      expect(controller.navigationMode, equals(NavigationMode.vehicle));

      // Open layers & offline cache bottom sheet and verify 360px layout without overflow
      await tester.tap(find.byTooltip('Capas del mapa y caché offline'));
      await tester.pumpAndSettle();

      expect(find.text('Capas del mapa'), findsOneWidget);
      expect(find.text('Híbrido'), findsOneWidget);
      expect(find.text('Satélite'), findsOneWidget);
      expect(find.text('Calles'), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('Mostrar polígonos de referencia'), findsOneWidget);
      expect(find.text('Guardar campus en caché'), findsOneWidget);
      expect(find.text('Limpiar caché'), findsOneWidget);

      await tester.tap(find.text('Satélite'));
      await tester.pump();
      expect(controller.mapLayer, equals(CampusMapLayerType.satellite));

      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(controller.showBuildingPolygons, isFalse);

      controller.dispose();
    });

    testWidgets(
        'UsacCampusMap renders legal attribution and performs debounced search safely',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = UsacCampusMapController(repository: repository);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Esri'), findsOneWidget);

      await tester.tap(find.byTooltip('Buscar en el campus'));
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'T-3');
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Edificio T-3'), findsWidgets);

      controller.dispose();
    });

    testWidgets(
        'UsacCampusMap enables covered routing mode when graph has covered edges',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final coveredRepo = CampusDataRepository();
      coveredRepo.loadFromJson(
        boundaryJson: {'type': 'FeatureCollection', 'features': []},
        buildingsJson: {
          'type': 'FeatureCollection',
          'features': [
            {
              'type': 'Feature',
              'properties': {
                'id': 't-3',
                'name': 'Edificio T-3',
                'code': 'T-3',
                'category': 'faculty',
                'floors_count': 4,
                'entrances': [
                  {
                    'id': 'e1',
                    'name': 'Puerta 1',
                    'lat': 14.5877,
                    'lng': -90.5532,
                    'nearest_node_id': 'n1',
                  }
                ],
              },
              'geometry': {
                'type': 'Polygon',
                'coordinates': [
                  [
                    [-90.5535, 14.5879],
                    [-90.5529, 14.5879],
                    [-90.5529, 14.5876],
                    [-90.5535, 14.5876],
                    [-90.5535, 14.5879],
                  ]
                ],
              },
            },
            {
              'type': 'Feature',
              'properties': {
                'id': 'biblio',
                'name': 'Biblioteca Central',
                'code': 'BIBLIO',
                'category': 'library',
                'floors_count': 3,
                'entrances': [
                  {
                    'id': 'e2',
                    'name': 'Puerta Norte',
                    'lat': 14.5870,
                    'lng': -90.5519,
                    'nearest_node_id': 'n2',
                  }
                ],
              },
              'geometry': {
                'type': 'Polygon',
                'coordinates': [
                  [
                    [-90.5521, 14.5871],
                    [-90.5516, 14.5871],
                    [-90.5516, 14.5866],
                    [-90.5521, 14.5866],
                    [-90.5521, 14.5871],
                  ]
                ],
              },
            },
          ],
        },
        graphJson: {
          'nodes': [
            {'id': 'n1', 'lat': 14.5877, 'lng': -90.5532},
            {'id': 'n2', 'lat': 14.5870, 'lng': -90.5519},
          ],
          'edges': [
            {'source': 'n1', 'target': 'n2', 'weight': 100.0, 'type': 'covered'},
            {'source': 'n2', 'target': 'n1', 'weight': 100.0, 'type': 'covered'},
          ],
        },
        poisJson: {'buildings': []},
      );

      final controller = UsacCampusMapController(repository: coveredRepo);
      expect(controller.hasCoveredPaths, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(controller: controller),
          ),
        ),
      );
      await tester.pump();

      controller.startRouteBetweenBuildings(
        origin: coveredRepo.buildingsById['t-3']!,
        destination: coveredRepo.buildingsById['biblio']!,
      );
      await tester.pump();

      expect(find.byTooltip('Ruta techada'), findsOneWidget);
      await tester.tap(find.byTooltip('Ruta techada'));
      await tester.pump();
      expect(controller.navigationMode, equals(NavigationMode.covered));

      controller.dispose();
    });
  });
}
