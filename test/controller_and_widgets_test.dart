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
      expect(find.text('Cómo llegar'), findsOneWidget);

      await tester.tap(find.text('Cómo llegar'));
      expect(chosenMode, equals(NavigationMode.pedestrian));

      expect(find.byTooltip('Ruta techada'), findsNothing);
      expect(find.byTooltip('Ruta accesible'), findsNothing);
      expect(find.byTooltip('Cambiar origen'), findsNothing);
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

      // Compact Google Maps/Waze default: floating category chips visible, explore sheet collapsed
      expect(find.byType(CampusExploreSheet), findsNothing);
      expect(find.text('Facultades'), findsOneWidget);
      expect(find.text('Cafeterías'), findsOneWidget);
      expect(find.byTooltip('Limpiar'), findsNothing);
      expect(find.byTooltip('A pie'), findsNothing);
      expect(find.byTooltip('En vehículo'), findsNothing);

      // Tap Facultades category chip -> opens compact explore sheet filtered to Edificio T-3
      await tester.tap(find.text('Facultades').first);
      await tester.pump();

      expect(find.byType(CampusExploreSheet), findsOneWidget);
      expect(find.text('Facultades'), findsOneWidget);
      expect(find.text('Todos'), findsNothing);
      expect(find.text('1'), findsNothing);
      expect(find.text('Edificio T-3'), findsOneWidget);
      expect(find.byTooltip('Limpiar'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(CampusExploreSheet),
          matching: find.byTooltip('Cerrar'),
        ),
        findsOneWidget,
      );

      // Tap X inside explore sheet -> closes explore sheet and restores full map visibility
      await tester.tap(
        find.descendant(
          of: find.byType(CampusExploreSheet),
          matching: find.byTooltip('Cerrar'),
        ),
      );
      await tester.pump();
      expect(find.byType(CampusExploreSheet), findsNothing);

      // Start route -> hides exploration sheet and shows ActiveRouteSummaryCard, TurnByTurnBanner, and mode selector
      final t3 = repository.buildingsById['t-3']!;
      final biblio = repository.buildingsById['biblio']!;
      controller.startRouteBetweenBuildings(origin: t3, destination: biblio);
      await tester.pump();

      expect(find.byType(TurnByTurnBanner), findsOneWidget);
      expect(find.byType(ActiveRouteSummaryCard), findsOneWidget);
      expect(find.text('Finalizar'), findsOneWidget);
      expect(find.text('Explorar'), findsNothing);
      expect(find.byTooltip('A pie'), findsOneWidget);
      expect(
        find.byTooltip('Ruta techada no disponible'),
        findsOneWidget,
      );
      expect(find.byTooltip('Ruta accesible'), findsOneWidget);
      expect(find.byTooltip('En vehículo'), findsOneWidget);
      expect(
        controller.alternativeRoutes.any((r) => r.mode == NavigationMode.covered),
        isFalse,
      );

      await tester.tap(
        find.byTooltip('Ruta techada no disponible'),
      );
      await tester.pump();
      expect(controller.navigationMode, equals(NavigationMode.pedestrian));

      await tester.tap(find.byTooltip('En vehículo'));
      await tester.pump();
      expect(controller.navigationMode, equals(NavigationMode.vehicle));

      // Open consolidated settings sheet and verify 360px layout without overflow
      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();

      expect(find.text('Opciones'), findsOneWidget);
      expect(find.text('Híbrido'), findsOneWidget);
      expect(find.text('Satélite'), findsOneWidget);
      expect(find.text('Calles'), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('Parqueos'), findsOneWidget);
      expect(find.text('Brújula'), findsOneWidget);
      expect(find.text('Polígonos'), findsNothing);
      expect(find.text('Caché'), findsNothing);
      expect(find.text('Guardar'), findsNothing);
      expect(find.text('Limpiar'), findsNothing);

      await tester.tap(find.text('Satélite'));
      await tester.pump();
      expect(controller.mapLayer, equals(CampusMapLayerType.satellite));

      await tester.ensureVisible(find.byType(Switch).at(0));
      expect(tester.widget<Switch>(find.byType(Switch).at(0)).value, isFalse);
      await tester.tap(find.byType(Switch).at(0));
      await tester.pump();
      expect(tester.widget<Switch>(find.byType(Switch).at(0)).value, isTrue);

      await tester.ensureVisible(find.byType(Switch).at(1));
      await tester.tap(find.byType(Switch).at(1));
      await tester.pump();
      expect(controller.followUserHeading, isTrue);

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

      // No floating attribution pill on the map; attribution lives inside Configuración
      expect(find.byType(CampusAttributionChip), findsNothing);
      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Esri'), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      // Interactive debounced search works without notifyListeners-in-build errors
      await tester.tap(find.byTooltip('Buscar'));
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'T-3');
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Edificio T-3'), findsWidgets);

      controller.dispose();
    });

    testWidgets(
        'UsacCampusMap supports dark theme and commercial extensibility hooks',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = UsacCampusMapController(repository: repository);
      final blockedFeatures = <String>[];

      final darkTheme = UsacMapTheme.fromBrightness(Brightness.dark);
      expect(darkTheme.isDark, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(
              controller: controller,
              theme: darkTheme,
              showExploreSheet: true,
              onArViewTap: () {},
              featureGate: (featureId) =>
                  featureId != CampusMapFeatures.vehicleRouting &&
                  featureId != CampusMapFeatures.arView,
              onFeatureGateBlocked: blockedFeatures.add,
              customMapLayers: const [
                MarkerLayer(
                  markers: [
                    Marker(
                      point: LatLng(14.5877, -90.5532),
                      width: 24,
                      height: 24,
                      child: Icon(Icons.local_offer, key: Key('promo_pin')),
                    ),
                  ],
                ),
              ],
              placeCardBuilder: (context, item, isSelected, onTap) {
                return GestureDetector(
                  onTap: onTap,
                  child: Container(
                    width: 140,
                    padding: const EdgeInsets.all(8),
                    color: darkTheme.surfaceMutedColor,
                    child: Text('CUSTOM:${item.name}'),
                  ),
                );
              },
              detailSheetFooterBuilder: (context, building, poi) {
                return const Text('FOOTER_PROMO_SLOT');
              },
            ),
          ),
        ),
      );
      await tester.pump();

      // Custom map layer and custom place card builder render properly
      expect(find.byKey(const Key('promo_pin')), findsOneWidget);
      expect(find.text('CUSTOM:Edificio T-3'), findsOneWidget);

      // Blocked AR feature inside consolidated settings triggers callback without crashing
      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Vista AR'));
      await tester.tap(find.text('Vista AR'));
      await tester.pumpAndSettle();
      expect(blockedFeatures, contains(CampusMapFeatures.arView));

      // Tapping custom place card opens PoiDetailSheet with custom footer
      await tester.tap(find.text('CUSTOM:Edificio T-3'));
      await tester.pumpAndSettle();
      expect(find.text('FOOTER_PROMO_SLOT'), findsOneWidget);

      // Close sheet and start route to test gated vehicle routing
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      final t3 = repository.buildingsById['t-3']!;
      final biblio = repository.buildingsById['biblio']!;
      controller.startRouteBetweenBuildings(origin: t3, destination: biblio);
      await tester.pump();

      await tester.tap(find.byTooltip('En vehículo'));
      await tester.pump();
      expect(blockedFeatures, contains(CampusMapFeatures.vehicleRouting));
      expect(controller.navigationMode, equals(NavigationMode.pedestrian));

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
            body: UsacCampusMap(
              controller: controller,
              showExploreSheet: true,
            ),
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

    test('UsacMapTheme and UsacMapPalette implement value equality and hashCode',
        () {
      final a = UsacMapTheme.fromPalette(UsacMapPalette.zanateLight);
      final b = UsacMapTheme.fromPalette(UsacMapPalette.zanateLight);
      final c = UsacMapTheme.fromPalette(UsacMapPalette.zanateDark);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
      expect(UsacMapPalette.zanateDark, equals(UsacMapPalette.zanateDark));
      expect(UsacMapPalette.zanateDark, isNot(equals(UsacMapPalette.zanateLight)));
    });

    testWidgets(
        'UsacCampusMap adapts automatically to host ThemeData when theme is null',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final hostTheme = ThemeData.dark(useMaterial3: true);
      final derived = UsacMapTheme.fromThemeData(hostTheme);
      expect(derived.isDark, isTrue);
      expect(derived.surfaceColor, equals(hostTheme.colorScheme.surface));

      final controller = UsacCampusMapController(repository: repository);
      await tester.pumpWidget(
        MaterialApp(
          theme: hostTheme,
          home: Scaffold(
            body: UsacCampusMap(
              controller: controller,
              showExploreSheet: true,
            ),
          ),
        ),
      );
      await tester.pump();

      final exploreSheet = tester.widget<CampusExploreSheet>(
        find.byType(CampusExploreSheet),
      );
      expect(exploreSheet.theme.isDark, isTrue);
      expect(
        exploreSheet.theme.surfaceColor,
        equals(hostTheme.colorScheme.surface),
      );

      controller.dispose();
    });

    test(
        'CampusMapLayerBuilder clusters nearby filtered pins at low zoom and expands at high zoom',
        () {
      final places = [
        CampusPlaceItem(
          id: 'p1',
          name: 'Lugar 1',
          code: 'L1',
          category: 'faculty',
          location: const LatLng(14.58770, -90.55320),
          building: repository.buildingsById['t-3'],
        ),
        CampusPlaceItem(
          id: 'p2',
          name: 'Lugar 2',
          code: 'L2',
          category: 'faculty',
          location: const LatLng(14.58775, -90.55325),
          building: repository.buildingsById['biblio'],
        ),
      ];

      LatLng? tappedCentroid;
      final clusteredMarkers = CampusMapLayerBuilder.buildMarkers(
        theme: const UsacMapTheme(),
        userLocation: null,
        userHeading: null,
        selectedBuilding: null,
        selectedPoi: null,
        selectedFloor: 1,
        currentRoute: null,
        filteredPlaces: places,
        showFilterPins: true,
        mapZoom: 14.5,
        onClusterTap: (c) => tappedCentroid = c,
        onUserLocationTap: null,
        onBuildingPinTap: (_) {},
        onPoiPinTap: (_, __) {},
      );

      expect(clusteredMarkers.length, equals(1));
      expect(clusteredMarkers.first.child, isA<Tooltip>());
      final tooltip = clusteredMarkers.first.child as Tooltip;
      expect(tooltip.message, equals('2 lugares'));
      final gesture = tooltip.child as GestureDetector;
      gesture.onTap?.call();
      expect(tappedCentroid, isNotNull);

      final expandedMarkers = CampusMapLayerBuilder.buildMarkers(
        theme: const UsacMapTheme(),
        userLocation: null,
        userHeading: null,
        selectedBuilding: null,
        selectedPoi: null,
        selectedFloor: 1,
        currentRoute: null,
        filteredPlaces: places,
        showFilterPins: true,
        mapZoom: 17.5,
        onUserLocationTap: null,
        onBuildingPinTap: (_) {},
        onPoiPinTap: (_, __) {},
      );

      expect(expandedMarkers.length, equals(2));
      expect(expandedMarkers.first.child, isA<CampusMapPin>());
    });

    test(
        'CampusMapLayerBuilder hides internal POIs on building selection and avoids overlapping route destination pins',
        () {
      final t3 = repository.buildingsById['t-3']!;
      final biblio = repository.buildingsById['biblio']!;

      // Building selected without active route:
      // internal POI ("Cajero 5B") is NOT rendered as a map pin; only the building pin appears.
      final selectedMarkers = CampusMapLayerBuilder.buildMarkers(
        theme: const UsacMapTheme(),
        userLocation: null,
        userHeading: null,
        selectedBuilding: t3,
        selectedPoi: null,
        selectedFloor: 1,
        currentRoute: null,
        filteredPlaces: const [],
        showFilterPins: false,
        onUserLocationTap: null,
        onBuildingPinTap: (_) {},
        onPoiPinTap: (_, __) {},
      );

      final selectedPins =
          selectedMarkers.where((m) => m.child is CampusMapPin).toList();
      expect(selectedPins.length, equals(1));
      expect(
        selectedMarkers.where((m) => m.child is Tooltip).length,
        equals(t3.entrances
            .where(
              (e) =>
                  DistanceCalculator.haversineDistance(e.location, t3.center) >=
                  10.0,
            )
            .length),
      );

      // With active route to t-3:
      // no entrance markers, no duplicate building pin, just origin + 1 destination CampusMapPin.
      final route = CampusRoute(
        points: [biblio.center, t3.entrances.first.location],
        nodes: [
          CampusNode(id: 'n2', location: biblio.center),
          CampusNode(id: 'n1', location: t3.entrances.first.location),
        ],
        edges: const [
          CampusEdge(source: 'n2', target: 'n1', weight: 100.0, type: 'walkway'),
        ],
        totalDistance: 100.0,
        estimatedTimeMinutes: 1.5,
        mode: NavigationMode.pedestrian,
        steps: const [],
      );

      final routeMarkers = CampusMapLayerBuilder.buildMarkers(
        theme: const UsacMapTheme(),
        userLocation: null,
        userHeading: null,
        selectedBuilding: t3,
        selectedPoi: null,
        selectedFloor: 1,
        currentRoute: route,
        filteredPlaces: [
          CampusPlaceItem(
            id: t3.id,
            name: t3.name,
            code: t3.code,
            category: t3.category,
            location: t3.center,
            building: t3,
          ),
        ],
        showFilterPins: true,
        onUserLocationTap: null,
        onBuildingPinTap: (_) {},
        onPoiPinTap: (_, __) {},
      );

      expect(routeMarkers.length, equals(2));
      expect(routeMarkers.where((m) => m.child is CampusMapPin).length, equals(1));
      expect(routeMarkers.last.point, equals(t3.entrances.first.location));
    });

    test(
        'CampusMapLayerBuilder draws smaller inner buildings above larger enclosing polygons and selects inner building on tap',
        () {
      const enclosingParking = CampusBuilding(
        id: 'parqueo_grande',
        name: 'Parqueo General',
        code: 'PQ',
        category: 'parking',
        floorsCount: 1,
        center: LatLng(14.58775, -90.55320),
        polygon: [
          LatLng(14.5882, -90.5540),
          LatLng(14.5882, -90.5525),
          LatLng(14.5873, -90.5525),
          LatLng(14.5873, -90.5540),
          LatLng(14.5882, -90.5540),
        ],
      );
      final innerT3 = repository.buildingsById['t-3']!;
      final buildings = [enclosingParking, innerT3];

      // Tap inside T-3 (even though enclosingParking is first in the list) -> picks T-3
      final hitInsideT3 = CampusMapLayerBuilder.resolveTappedBuilding(
        buildings,
        innerT3.center,
      );
      expect(hitInsideT3?.id, equals('t-3'));

      // Tap in parking outside T-3 -> picks enclosingParking
      final hitParkingOnly = CampusMapLayerBuilder.resolveTappedBuilding(
        buildings,
        const LatLng(14.5881, -90.5539),
      );
      expect(hitParkingOnly?.id, equals('parqueo_grande'));

      // Polygon draw order: larger parking first (underneath), inner T-3 second (on top)
      final polygons = CampusMapLayerBuilder.buildBuildingPolygons(
        buildings: buildings,
        selectedBuilding: null,
        activeLayer: CampusMapLayerType.streets,
        theme: const UsacMapTheme(),
      );
      expect(polygons.length, equals(2));
      expect(polygons.first.points.length, equals(enclosingParking.polygon.length));
      expect(polygons.first.points.first, equals(enclosingParking.polygon.first));
      expect(polygons.last.points.first, equals(innerT3.polygon.first));
    });
  });
}
