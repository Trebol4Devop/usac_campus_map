import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart' hide NavigationMode;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:usac_campus_map/usac_campus_map.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GpsKalmanFilter tests', () {
    test('discards low-accuracy readings and smooths valid fixes', () {
      final filter = GpsKalmanFilter(maxAccuracyMeters: 25.0);
      final t0 = DateTime(2026, 11, 30, 12, 0, 0);

      // Degraded reading (> 25 m) is discarded
      final bad = filter.process(
        location: const LatLng(14.5860, -90.5520),
        accuracyMeters: 60.0,
        timestamp: t0,
      );
      expect(bad, isNull);
      expect(filter.hasEstimate, isFalse);

      // First valid fix initializes filter
      final first = filter.process(
        location: const LatLng(14.5860, -90.5520),
        accuracyMeters: 5.0,
        timestamp: t0.add(const Duration(seconds: 1)),
      );
      expect(first, isNotNull);
      expect(first!.location.latitude, closeTo(14.5860, 1e-6));

      // Noisy subsequent fix is pulled toward previous estimate instead of jumping
      final second = filter.process(
        location: const LatLng(14.5865, -90.5520),
        accuracyMeters: 20.0,
        timestamp: t0.add(const Duration(seconds: 2)),
      );
      expect(second, isNotNull);
      expect(second!.location.latitude, greaterThan(14.5860));
      expect(second.location.latitude, lessThan(14.5865));

      filter.reset();
      expect(filter.hasEstimate, isFalse);
    });
  });

  group('CampusHeadingFusion tests', () {
    test('prioritizes GPS heading while moving and fuses compass when stationary',
        () {
      final fusion = CampusHeadingFusion(
        gpsSpeedThresholdMps: 0.8,
        smoothingAlpha: 0.5,
      );

      // Stationary -> compass updates heading
      expect(fusion.updateFromCompass(10.0), closeTo(10.0, 0.1));

      // Circular wraparound 355 -> 5 averages near 0, not 180
      final wrap = CampusHeadingFusion(smoothingAlpha: 0.5);
      wrap.updateFromCompass(355.0);
      final blended = wrap.updateFromCompass(5.0);
      expect(blended, isNotNull);
      expect(blended! < 15.0 || blended > 345.0, isTrue);

      // Moving fast -> GPS heading overrides compass
      final moving = fusion.updateFromGps(gpsHeading: 90.0, speedMps: 2.0);
      expect(moving, isNotNull);
      final ignoredCompass = fusion.updateFromCompass(270.0);
      expect(ignoredCompass, equals(moving));
    });
  });

  group('Smart Turn-by-Turn, Alternative Routes & Incident-Aware A*', () {
    late CampusDataRepository repository;
    late RouteEngine routeEngine;

    setUp(() {
      repository = CampusDataRepository();
      repository.loadFromJson(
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
              },
              'geometry': {
                'type': 'Polygon',
                'coordinates': [
                  [
                    [-90.5522, 14.5866],
                    [-90.5518, 14.5866],
                    [-90.5518, 14.5864],
                    [-90.5522, 14.5864],
                    [-90.5522, 14.5866],
                  ]
                ],
              },
            },
          ],
        },
        graphJson: {
          'nodes': [
            {'id': 'a', 'lat': 14.5860, 'lng': -90.5520},
            {'id': 'b', 'lat': 14.5863, 'lng': -90.5520},
            {'id': 'c', 'lat': 14.5866, 'lng': -90.5520},
            {'id': 'd', 'lat': 14.5863, 'lng': -90.5515},
            {'id': 'e', 'lat': 14.5866, 'lng': -90.5515},
          ],
          'edges': [
            {'source': 'a', 'target': 'b', 'weight': 33.0, 'type': 'walkway'},
            {'source': 'b', 'target': 'c', 'weight': 33.0, 'type': 'walkway'},
            {'source': 'a', 'target': 'd', 'weight': 60.0, 'type': 'covered'},
            {'source': 'd', 'target': 'e', 'weight': 35.0, 'type': 'covered'},
            {'source': 'e', 'target': 'c', 'weight': 55.0, 'type': 'covered'},
          ],
        },
        poisJson: {'buildings': []},
      );
      routeEngine = RouteEngine(repository: repository);
    });

    test('merges colinear segments, uses natural Spanish, and includes landmarks',
        () {
      final route = routeEngine.findRoute(
        origin: const LatLng(14.5860, -90.5520),
        destinationId: 'c',
        mode: NavigationMode.pedestrian,
      );

      expect(route, isNotNull);
      // a->b->c are two colinear walkway segments merged into 1 instruction + arrive
      expect(route!.steps.length, equals(2));
      expect(route.steps.first.instruction, contains('el andador'));
      expect(route.steps.first.instruction, isNot(contains('walkway')));
      expect(route.steps.first.distance, closeTo(66.0, 0.1));
    });

    test('avoids closed edges when closure incident is active and computes alternatives',
        () {
      final alternatives = routeEngine.findAlternativeRoutes(
        origin: const LatLng(14.5860, -90.5520),
        destinationId: 'c',
      );
      expect(alternatives.length, greaterThanOrEqualTo(2));

      final closure = CampusIncident(
        id: 'inc_1',
        type: CampusIncidentType.closure,
        location: const LatLng(14.5863, -90.5520),
        radiusMeters: 20.0,
        title: 'Paso cerrado',
        createdAt: DateTime(2026, 11, 30, 12, 0),
        expiresAt: DateTime(2026, 11, 30, 14, 0),
      );

      final rerouted = routeEngine.findRoute(
        origin: const LatLng(14.5860, -90.5520),
        destinationId: 'c',
        mode: NavigationMode.pedestrian,
        activeIncidents: [closure],
      );

      expect(rerouted, isNotNull);
      expect(rerouted!.nodes.map((n) => n.id), contains('d'));
    });

    test('InMemoryCampusIncidentRepository filters expired incidents automatically',
        () {
      final repo = InMemoryCampusIncidentRepository.isolated();
      final t0 = DateTime(2026, 11, 30, 10, 0);

      repo.reportIncident(
        type: CampusIncidentType.gateCongestion,
        location: const LatLng(14.5860, -90.5520),
        duration: const Duration(minutes: 30),
        now: t0,
      );

      expect(repo.getActiveIncidents(now: t0.add(const Duration(minutes: 10))),
          hasLength(1));
      expect(repo.getActiveIncidents(now: t0.add(const Duration(minutes: 45))),
          isEmpty);
    });
  });

  group('CampusOtaService real SHA-256 verification and hot reload', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('usac_ota_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('downloads OTA manifest, verifies SHA-256, and reloads controller',
        () async {
      final boundaryBytes = utf8.encode(jsonEncode({
        'type': 'FeatureCollection',
        'features': [],
      }));
      final buildingsBytes = utf8.encode(jsonEncode({
        'type': 'FeatureCollection',
        'features': [
          {
            'type': 'Feature',
            'properties': {
              'id': 'ota-b1',
              'name': 'Edificio OTA Nuevo',
              'code': 'OTA-1',
              'category': 'faculty',
              'floors_count': 2,
            },
            'geometry': {
              'type': 'Polygon',
              'coordinates': [
                [
                  [-90.5521, 14.5861],
                  [-90.5519, 14.5861],
                  [-90.5519, 14.5859],
                  [-90.5521, 14.5859],
                  [-90.5521, 14.5861],
                ]
              ],
            },
          },
        ],
      }));
      final graphBytes = utf8.encode(jsonEncode({
        'nodes': [
          {'id': 'n1', 'lat': 14.5860, 'lng': -90.5520},
        ],
        'edges': [],
      }));
      final poisBytes = utf8.encode(jsonEncode({'buildings': []}));

      String digestOf(List<int> b) => sha256.convert(b).toString();

      final manifestBody = jsonEncode({
        'version': '2026.11.30',
        'boundary': {
          'url': 'https://ota.example.com/boundary.geojson',
          'sha256': digestOf(boundaryBytes),
        },
        'buildings': {
          'url': 'https://ota.example.com/buildings.geojson',
          'sha256': digestOf(buildingsBytes),
        },
        'graph': {
          'url': 'https://ota.example.com/graph.json',
          'sha256': digestOf(graphBytes),
        },
        'pois': {
          'url': 'https://ota.example.com/pois.json',
          'sha256': digestOf(poisBytes),
        },
      });

      final client = MockClient((req) async {
        switch (req.url.toString()) {
          case 'https://ota.example.com/manifest.json':
            return http.Response(manifestBody, 200);
          case 'https://ota.example.com/boundary.geojson':
            return http.Response.bytes(boundaryBytes, 200);
          case 'https://ota.example.com/buildings.geojson':
            return http.Response.bytes(buildingsBytes, 200);
          case 'https://ota.example.com/graph.json':
            return http.Response.bytes(graphBytes, 200);
          case 'https://ota.example.com/pois.json':
            return http.Response.bytes(poisBytes, 200);
          default:
            return http.Response('Not found', 404);
        }
      });

      final ota = CampusOtaService(
        httpClient: client,
        baseDirectoryResolver: () async => tempDir,
      );
      final controller = UsacCampusMapController();

      final result = await controller.syncCampusDataOta(
        manifestUri: Uri.parse('https://ota.example.com/manifest.json'),
        otaService: ota,
      );

      expect(result.updated, isTrue);
      expect(result.toVersion, equals('2026.11.30'));
      expect(controller.buildings.single.id, equals('ota-b1'));
      expect(await ota.getCachedVersion(), equals('2026.11.30'));

      // Second sync with same version skips download
      final second = await controller.syncCampusDataOta(
        manifestUri: Uri.parse('https://ota.example.com/manifest.json'),
        otaService: ota,
      );
      expect(second.updated, isFalse);

      ota.dispose();
      controller.dispose();
    });

    test('rejects OTA update when SHA-256 checksum mismatches', () async {
      final client = MockClient((req) async {
        if (req.url.toString().endsWith('manifest.json')) {
          return http.Response(
            jsonEncode({
              'version': '2.0.0',
              'boundary': {
                'url': 'https://ota.example.com/b.json',
                'sha256': '0000badchecksum',
              },
              'buildings': {'url': 'https://ota.example.com/b.json'},
              'graph': {'url': 'https://ota.example.com/b.json'},
              'pois': {'url': 'https://ota.example.com/b.json'},
            }),
            200,
          );
        }
        return http.Response('{"type":"FeatureCollection","features":[]}', 200);
      });

      final ota = CampusOtaService(
        httpClient: client,
        baseDirectoryResolver: () async => tempDir,
      );

      final result = await ota.checkAndDownloadUpdate(
        manifestUri: Uri.parse('https://ota.example.com/manifest.json'),
      );
      expect(result.updated, isFalse);
      expect(result.hasError, isTrue);
      expect(result.errorMessage, contains('SHA-256'));
      expect(await ota.hasCachedDataset(), isFalse);
      ota.dispose();
    });
  });

  group('CampusVectorTileConfig & Vector Styles', () {
    test('light and dark vector styles parse cleanly via ThemeReader', () {
      final reader = vtr.ThemeReader();
      final lightTheme = reader.read(CampusVectorMapStyles.light());
      final darkTheme = reader.read(CampusVectorMapStyles.dark());

      expect(lightTheme.layers, isNotEmpty);
      expect(darkTheme.layers, isNotEmpty);

      const pmtiles = CampusVectorTileConfig.pmtiles(
        source: 'https://cdn.example.com/usac.pmtiles',
      );
      expect(pmtiles.isPmtiles, isTrue);
      expect(pmtiles.isNetworkMvt, isFalse);

      final maptiler = CampusVectorTileConfig.mapTiler(apiKey: 'test_key');
      expect(maptiler.isNetworkMvt, isTrue);
      expect(maptiler.urlTemplate, contains('test_key'));
    });
  });

  group('Widget integration: Compass, Incident Reporting & Alternatives', () {
    testWidgets(
        'UsacCampusMap compass toggles followUserHeading and incident sheet reports alert',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = CampusDataRepository();
      repo.loadFromJson(
        boundaryJson: {'type': 'FeatureCollection', 'features': []},
        buildingsJson: {'type': 'FeatureCollection', 'features': []},
        graphJson: {'nodes': [], 'edges': []},
        poisJson: {'buildings': []},
      );
      final controller = UsacCampusMapController(repository: repo);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(controller: controller),
          ),
        ),
      );
      await tester.pump();

      expect(controller.followUserHeading, isFalse);
      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(Switch).at(1));
      await tester.tap(find.byType(Switch).at(1));
      await tester.pump();
      expect(controller.followUserHeading, isTrue);

      await tester.ensureVisible(find.text('Reportar alerta'));
      await tester.tap(find.text('Reportar alerta'));
      await tester.pumpAndSettle();

      expect(find.text('Reportar alerta'), findsWidgets);
      await tester.tap(find.text('Publicar'));
      await tester.pumpAndSettle();

      expect(controller.activeIncidents, hasLength(1));
      controller.dispose();
    });

    testWidgets(
        'How-to-get-here without GPS opens origin picker, traces route, and opens step list sheet',
        (tester) async {
      tester.view.physicalSize = const Size(400, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = CampusDataRepository();
      repo.loadFromJson(
        boundaryJson: {'type': 'FeatureCollection', 'features': []},
        buildingsJson: {
          'type': 'FeatureCollection',
          'features': [
            {
              'type': 'Feature',
              'properties': {
                'id': 't-1',
                'name': 'Edificio T-1 (Facultad de Arquitectura)',
                'code': 'T-1',
                'category': 'faculty',
                'floors_count': 3,
                'entrances': [
                  {
                    'id': 't-1-e0',
                    'name': 'Puerta Principal',
                    'lat': 14.5884,
                    'lng': -90.5532,
                    'nearest_node_id': 'n_t1',
                  },
                ],
              },
              'geometry': {
                'type': 'Polygon',
                'coordinates': [
                  [
                    [-90.5534, 14.5885],
                    [-90.5530, 14.5885],
                    [-90.5530, 14.5882],
                    [-90.5534, 14.5882],
                    [-90.5534, 14.5885],
                  ]
                ],
              },
            },
          ],
        },
        graphJson: {
          'nodes': [
            {'id': 'n_center', 'lat': 14.5868, 'lng': -90.5518},
            {'id': 'n_mid_walk', 'lat': 14.5876, 'lng': -90.5525},
            {'id': 'n_mid_cov', 'lat': 14.5875, 'lng': -90.5519},
            {'id': 'n_t1', 'lat': 14.5884, 'lng': -90.5532},
          ],
          'edges': [
            {
              'source': 'n_center',
              'target': 'n_mid_walk',
              'weight': 110.0,
              'type': 'walkway',
            },
            {
              'source': 'n_mid_walk',
              'target': 'n_t1',
              'weight': 110.0,
              'type': 'walkway',
            },
            {
              'source': 'n_center',
              'target': 'n_mid_cov',
              'weight': 90.0,
              'type': 'covered',
            },
            {
              'source': 'n_mid_cov',
              'target': 'n_t1',
              'weight': 180.0,
              'type': 'covered',
            },
          ],
        },
        poisJson: {'buildings': []},
      );

      final controller = UsacCampusMapController(repository: repo);
      expect(controller.userLocation, isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(
              controller: controller,
              theme: const UsacMapTheme(offlineOnly: true),
              showExploreSheet: true,
            ),
          ),
        ),
      );
      await tester.pump();

      // Tap T-1 place card in the bottom explore sheet -> opens PoiDetailSheet
      await tester.tap(find.text('Edificio T-1'));
      await tester.pumpAndSettle();
      expect(find.text('Cómo llegar'), findsOneWidget);

      // Tap "Cómo llegar" without GPS -> opens CampusOriginPickerSheet
      await tester.ensureVisible(find.text('Cómo llegar'));
      await tester.tap(find.text('Cómo llegar'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Cómo llegar'), findsNothing);
      expect(find.text('Origen'), findsOneWidget);
      expect(find.text('Centro del Campus'), findsOneWidget);

      // Select Campus Center origin -> traces route to T-1 and highlights alternative chip
      await tester.tap(find.text('Centro del Campus'));
      await tester.pumpAndSettle();

      expect(controller.currentRoute, isNotNull);
      expect(find.byType(TurnByTurnBanner), findsOneWidget);
      expect(find.byType(ActiveRouteSummaryCard), findsOneWidget);
      expect(find.byType(CampusNavigationModeSelector), findsOneWidget);
      expect(find.byTooltip('Capas'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ActiveRouteSummaryCard),
          matching: find.byTooltip('Configuración'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ActiveRouteSummaryCard),
          matching: find.byTooltip('Centrar'),
        ),
        findsOneWidget,
      );

      // Dynamic single step only: no steps list icon, no duplicate X button, no "Peatonal" label
      expect(find.byIcon(CampusUiIcons.stepsList), findsNothing);
      expect(find.byTooltip('Cerrar navegación'), findsNothing);
      expect(find.text('Peatonal'), findsNothing);
      expect(
        find.text(controller.currentRoute!.steps.first.instruction),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      controller.dispose();
    });

    testWidgets('showAllCampusPlacesModal renders ListTile items cleanly',
        (tester) async {
      const theme = UsacMapTheme();
      final items = [
        const CampusPlaceItem(
          id: 't-1',
          name: 'Edificio T-1',
          code: 'T-1',
          category: 'faculty',
          location: LatLng(14.5884, -90.5532),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showAllCampusPlacesModal(
                  context: context,
                  title: 'Explorar Campus',
                  items: items,
                  theme: theme,
                  onPlaceSelected: (_) {},
                ),
                child: const Text('Abrir modal'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir modal'));
      await tester.pumpAndSettle();

      expect(find.byType(ListTile), findsOneWidget);
      expect(find.text('Edificio T-1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'CampusVectorTileConfig.openFreeMap configures TileJSON and CampusVectorTileLayer resolves it',
        (tester) async {
      final config = CampusVectorTileConfig.openFreeMap();
      expect(config.isTileJson, isTrue);
      expect(config.tileJsonUrl, equals('https://tiles.openfreemap.org/planet'));
      expect(config.headers['User-Agent'], contains('usac_campus_map'));
      expect(config.attribution, contains('OpenFreeMap'));

      var tileJsonRequested = false;
      String? capturedUa;
      final mockClient = MockClient((req) async {
        if (req.url.toString() == 'https://tiles.openfreemap.org/planet') {
          tileJsonRequested = true;
          capturedUa = req.headers['User-Agent'];
          return http.Response(
            jsonEncode({
              'tilejson': '3.0.0',
              'tiles': [
                'https://tiles.openfreemap.org/planet/test/{z}/{x}/{y}.pbf',
              ],
              'maxzoom': 14,
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlutterMap(
              options: const MapOptions(
                initialCenter: LatLng(14.5868, -90.5518),
                initialZoom: 16.5,
              ),
              children: [
                CampusVectorTileLayer(
                  config: config,
                  httpClient: mockClient,
                  fallbackBuilder: (_) =>
                      const SizedBox(key: Key('vector_fallback')),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('vector_fallback')), findsOneWidget);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      expect(tileJsonRequested, isTrue);
      expect(capturedUa, contains('usac_campus_map'));
      expect(find.byType(CampusVectorTileLayer), findsOneWidget);
    });

    test(
        'Real campus assets route reliably to T-1 from Campus Center and T-3',
        () async {
      final repo = CampusDataRepository();
      await repo.loadFromAssets(useIsolate: false);
      expect(repo.isLoaded, isTrue);
      expect(repo.buildingsById.containsKey('t-1'), isTrue);
      expect(repo.buildingsById.containsKey('t-3'), isTrue);

      final engine = RouteEngine(repository: repo);
      final routeFromCenter = engine.findRoute(
        origin: const LatLng(14.5868, -90.5518),
        destinationId: 't-1',
        mode: NavigationMode.pedestrian,
      );
      expect(routeFromCenter, isNotNull);
      expect(routeFromCenter!.points.length, greaterThanOrEqualTo(2));
      expect(routeFromCenter.steps, isNotEmpty);

      final routeFromT3 = engine.findRouteBetweenBuildings(
        originBuildingId: 't-3',
        destinationBuildingId: 't-1',
        mode: NavigationMode.pedestrian,
      );
      expect(routeFromT3, isNotNull);
      expect(routeFromT3!.totalDistance, greaterThan(0.0));
      expect(routeFromT3.steps.last.type, equals('arrive'));

      final alternatives = engine.findAlternativeRoutes(
        origin: const LatLng(14.5868, -90.5518),
        destinationId: 't-1',
      );
      expect(alternatives, isNotEmpty);
    });
  });

  group('Modular Palettes & Responsive PC / Tablet / Mobile UI', () {
    CampusDataRepository buildMultiFloorRepo() {
      final repo = CampusDataRepository();
      repo.loadFromJson(
        boundaryJson: {'type': 'FeatureCollection', 'features': []},
        buildingsJson: {
          'type': 'FeatureCollection',
          'features': [
            {
              'type': 'Feature',
              'properties': {
                'id': 't-1',
                'name': 'Edificio T-1 (Arquitectura)',
                'code': 'T-1',
                'category': 'faculty',
                'floors_count': 3,
                'entrances': [
                  {
                    'id': 't-1-e0',
                    'name': 'Puerta Principal',
                    'lat': 14.5884,
                    'lng': -90.5532,
                    'nearest_node_id': 'n_t1',
                  },
                ],
              },
              'geometry': {
                'type': 'Polygon',
                'coordinates': [
                  [
                    [-90.5534, 14.5885],
                    [-90.5530, 14.5885],
                    [-90.5530, 14.5882],
                    [-90.5534, 14.5882],
                    [-90.5534, 14.5885],
                  ]
                ],
              },
            },
          ],
        },
        graphJson: {
          'nodes': [
            {'id': 'n_center', 'lat': 14.5868, 'lng': -90.5518},
            {'id': 'n_mid_walk', 'lat': 14.5876, 'lng': -90.5525},
            {'id': 'n_t1', 'lat': 14.5884, 'lng': -90.5532},
          ],
          'edges': [
            {
              'source': 'n_center',
              'target': 'n_mid_walk',
              'weight': 110.0,
              'type': 'walkway',
            },
            {
              'source': 'n_mid_walk',
              'target': 'n_t1',
              'weight': 110.0,
              'type': 'walkway',
            },
          ],
        },
        poisJson: {'buildings': []},
      );
      return repo;
    }

    test(
        'UsacMapPalette presets and UsacMapTheme defaults use Zanate-only tokens and stripCampusParenthetical cleans UI labels',
        () {
      expect(UsacMapPalette.presets, hasLength(2));

      const defaultLightTheme = UsacMapTheme();
      expect(defaultLightTheme.isDark, isFalse);
      expect(defaultLightTheme.primaryColor, equals(const Color(0xFF0B0D10)));
      expect(defaultLightTheme.accentColor, equals(const Color(0xFFF5C518)));

      const defaultDarkTheme = UsacMapTheme.dark();
      expect(defaultDarkTheme.isDark, isTrue);
      expect(defaultDarkTheme.primaryColor, equals(const Color(0xFFF5C518)));
      expect(defaultDarkTheme.onPrimaryColor, equals(const Color(0xFF0B0D10)));

      final zanateLightTheme =
          UsacMapTheme.fromPalette(UsacMapPalette.zanateLight);
      expect(zanateLightTheme.isDark, isFalse);
      expect(zanateLightTheme.primaryColor, equals(const Color(0xFF0B0D10)));
      expect(zanateLightTheme.onPrimaryColor, equals(Colors.white));
      expect(zanateLightTheme.accentColor, equals(const Color(0xFFF5C518)));
      expect(zanateLightTheme.borderColor, equals(const Color(0xFFE2E8F0)));
      expect(zanateLightTheme.controlBorderRadius, equals(12.0));
      expect(zanateLightTheme.sheetBorderRadius, equals(16.0));

      final zanateDarkTheme =
          UsacMapTheme.fromPalette(UsacMapPalette.zanateDark);
      expect(zanateDarkTheme.isDark, isTrue);
      expect(zanateDarkTheme.primaryColor, equals(const Color(0xFFF5C518)));
      expect(zanateDarkTheme.onPrimaryColor, equals(const Color(0xFF0B0D10)));
      expect(zanateDarkTheme.surfaceColor, equals(const Color(0xFF14181F)));
      expect(zanateDarkTheme.borderColor, equals(const Color(0xFF28303D)));

      expect(
        stripCampusParenthetical('Edificio T-1 (Facultad de Arquitectura)'),
        equals('Edificio T-1'),
      );
      expect(
        stripCampusParenthetical('Acceso Sur (Frente a T-4)'),
        equals('Acceso Sur'),
      );
    });

    testWidgets(
        'Desktop layout (1280x800) shows DeepSeek-style collapse rail, icon-only dark mode, inline inspector, and zero parentheses',
        (tester) async {
      void expectNoParenthesesOnScreen() {
        for (final widget in tester.widgetList<Text>(find.byType(Text))) {
          final data = widget.data ?? '';
          expect(
            data.contains('(') || data.contains(')'),
            isFalse,
            reason: 'Unexpected parentheses in rendered Text: "$data"',
          );
        }
      }

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = UsacCampusMapController(
        repository: buildMultiFloorRepo(),
      );
      var darkToggled = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(
              controller: controller,
              theme: UsacMapTheme.fromPalette(
                UsacMapPalette.zanateLight,
                offlineOnly: true,
              ),
              initiallyExpandSidePanel: true,
              showThemeToggle: true,
              onToggleDarkMode: () => darkToggled++,
            ),
          ),
        ),
      );
      await tester.pump();

      // Docked side panel on PC; no bottom explore sheet or floating FloorSelector
      expect(find.byType(CampusSidePanel), findsOneWidget);
      expect(find.byType(CampusCollapsedSideRail), findsNothing);
      final sidePanelWidget =
          tester.widget<CampusSidePanel>(find.byType(CampusSidePanel));
      expect(sidePanelWidget.width, equals(360.0));
      expect(find.byType(CampusExploreSheet), findsNothing);
      expect(find.byType(FloorSelector), findsNothing);
      expect(find.byType(CampusAttributionChip), findsNothing);
      expect(find.byTooltip('Configuración'), findsOneWidget);
      expect(find.text('Modo oscuro'), findsNothing);
      expectNoParenthesesOnScreen();

      // Icon-only dark mode button triggers callback
      await tester.tap(find.byIcon(CampusUiIcons.moon));
      await tester.pump();
      expect(darkToggled, equals(1));

      // Collapse panel -> returns cleanly to Google Maps Web full-bleed floating bar
      await tester.tap(find.byTooltip('Contraer panel'));
      await tester.pumpAndSettle();
      expect(find.byType(CampusSidePanel), findsNothing);
      expect(find.byType(CampusSearchOverlay), findsOneWidget);
      expect(find.byType(CampusCategoryBar), findsOneWidget);
      expect(find.byTooltip('Configuración'), findsOneWidget);

      // Tap a category chip -> re-opens CampusSidePanel
      await tester.tap(find.text('Facultades').first);
      await tester.pumpAndSettle();
      expect(find.byType(CampusSidePanel), findsOneWidget);

      // Select T-1 from side directory -> opens inline inspector (no ModalBottomSheet)
      await tester.tap(find.text('Edificio T-1'));
      await tester.pumpAndSettle();

      expect(find.text('Volver'), findsNothing);
      expect(find.text('Opiniones ›'), findsNothing);
      expect(find.text('3 niveles'), findsOneWidget);
      expect(find.text('Nivel 2'), findsNothing);
      expectNoParenthesesOnScreen();

      // Click "Cómo llegar" inline -> opens Dialog origin picker -> traces route inline
      await tester.ensureVisible(find.text('Cómo llegar'));
      await tester.tap(find.text('Cómo llegar'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Origen'), findsOneWidget);
      expectNoParenthesesOnScreen();

      await tester.tap(find.text('Centro del Campus'));
      await tester.pumpAndSettle();

      expect(controller.currentRoute, isNotNull);
      expect(find.text('Finalizar'), findsOneWidget);
      expect(
        find.text(controller.currentRoute!.steps.first.instruction),
        findsOneWidget,
      );
      expect(find.text('Ha llegado a su destino'), findsNothing);
      expectNoParenthesesOnScreen();

      // Open docked right settings drawer
      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();
      expect(find.byType(CampusSettingsPanel), findsOneWidget);
      expect(find.text('Opciones'), findsOneWidget);
      expect(find.text('Modo oscuro'), findsNothing);
      expect(find.text('Polígonos'), findsNothing);
      expect(find.text('Caché'), findsNothing);
      expect(find.byIcon(CampusUiIcons.moon), findsOneWidget);
      expectNoParenthesesOnScreen();
      expect(tester.takeException(), isNull);

      controller.dispose();
    });

    testWidgets(
        'Tablet layout (800x700) shows 310px side panel and adaptive Dialogs',
        (tester) async {
      tester.view.physicalSize = const Size(800, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = UsacCampusMapController(
        repository: buildMultiFloorRepo(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(
              controller: controller,
              theme: UsacMapTheme.fromPalette(
                UsacMapPalette.zanateDark,
                offlineOnly: true,
              ),
              initiallyExpandSidePanel: true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(CampusSidePanel), findsOneWidget);
      final sidePanelWidget =
          tester.widget<CampusSidePanel>(find.byType(CampusSidePanel));
      expect(sidePanelWidget.width, equals(310.0));

      // Open settings drawer and trigger Reportar alerta -> opens Dialog on Tablet
      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Reportar alerta'));
      await tester.tap(find.text('Reportar alerta'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Reportar alerta'), findsWidgets);
      expect(tester.takeException(), isNull);

      controller.dispose();
    });

    testWidgets(
        'Mobile layout (360x740) renders flush docked search bar with Configuración button, hides floating FloorSelector, and has zero overflows',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = UsacCampusMapController(
        repository: buildMultiFloorRepo(),
      );
      controller.selectBuilding('t-1');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(
              controller: controller,
              theme: UsacMapTheme.fromPalette(
                UsacMapPalette.zanateLight,
                offlineOnly: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(CampusSidePanel), findsNothing);
      expect(find.byType(FloorSelector), findsNothing);
      expect(find.byType(CampusSearchOverlay), findsOneWidget);
      expect(find.byTooltip('Configuración'), findsOneWidget);

      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();
      expect(find.text('Opciones'), findsOneWidget);
      expect(find.text('Nivel · Edificio T-1'), findsNothing);
      expect(tester.takeException(), isNull);

      controller.dispose();
    });

    testWidgets(
        'Tapping Cómo llegar with active GPS still opens CampusOriginPickerSheet showing Mi ubicación and buildings',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = CampusDataRepository()
        ..loadFromJson(
          boundaryJson: {'type': 'FeatureCollection', 'features': []},
          buildingsJson: {
            'type': 'FeatureCollection',
            'features': [
              {
                'type': 'Feature',
                'properties': {
                  'id': 't-1',
                  'name': 'Edificio T-1',
                  'code': 'T-1',
                  'category': 'faculty',
                  'floors_count': 1,
                  'entrances': [
                    {
                      'id': 't-1-e0',
                      'name': 'Puerta Principal',
                      'lat': 14.5884,
                      'lng': -90.5532,
                      'nearest_node_id': 'n_t1',
                    },
                  ],
                },
                'geometry': {
                  'type': 'Polygon',
                  'coordinates': [
                    [
                      [-90.5534, 14.5885],
                      [-90.5530, 14.5885],
                      [-90.5530, 14.5882],
                      [-90.5534, 14.5882],
                      [-90.5534, 14.5885],
                    ]
                  ],
                },
              },
              {
                'type': 'Feature',
                'properties': {
                  'id': 't-3',
                  'name': 'Edificio T-3',
                  'code': 'T-3',
                  'category': 'faculty',
                  'floors_count': 1,
                  'entrances': [
                    {
                      'id': 't-3-e0',
                      'name': 'Puerta Principal',
                      'lat': 14.5868,
                      'lng': -90.5518,
                      'nearest_node_id': 'n_t3',
                    },
                  ],
                },
                'geometry': {
                  'type': 'Polygon',
                  'coordinates': [
                    [
                      [-90.5520, 14.5870],
                      [-90.5516, 14.5870],
                      [-90.5516, 14.5866],
                      [-90.5520, 14.5866],
                      [-90.5520, 14.5870],
                    ]
                  ],
                },
              },
            ],
          },
          graphJson: {
            'nodes': [
              {'id': 'n_t3', 'lat': 14.5868, 'lng': -90.5518},
              {'id': 'n_t1', 'lat': 14.5884, 'lng': -90.5532},
            ],
            'edges': [
              {
                'source': 'n_t3',
                'target': 'n_t1',
                'weight': 200.0,
                'type': 'walkway',
              },
            ],
          },
          poisJson: {'buildings': []},
        );

      final controller = UsacCampusMapController(repository: repo);
      controller.updateUserLocation(const LatLng(14.5872, -90.5535));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsacCampusMap(
              controller: controller,
              theme: const UsacMapTheme(offlineOnly: true),
              showExploreSheet: true,
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Edificio T-1'));
      await tester.pumpAndSettle();
      expect(find.text('Cómo llegar'), findsOneWidget);

      await tester.ensureVisible(find.text('Cómo llegar'));
      await tester.tap(find.text('Cómo llegar'));
      await tester.pumpAndSettle();

      expect(find.text('Origen'), findsOneWidget);
      expect(find.text('Mi ubicación'), findsOneWidget);
      expect(find.text('Edificio T-3'), findsWidgets);

      await tester.tap(find.text('Mi ubicación'));
      await tester.pumpAndSettle();

      expect(controller.currentRoute, isNotNull);
      expect(tester.takeException(), isNull);

      controller.dispose();
    });
  });
}
