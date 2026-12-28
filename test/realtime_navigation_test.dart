import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:usac_campus_map/usac_campus_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CampusRoute testRoute;

  setUp(() {
    testRoute = const CampusRoute(
      points: [
        LatLng(14.5860, -90.5520),
        LatLng(14.5865, -90.5520),
        LatLng(14.5870, -90.5520),
        LatLng(14.5870, -90.5510),
      ],
      nodes: [
        CampusNode(id: 'n1', location: LatLng(14.5860, -90.5520)),
        CampusNode(id: 'n2', location: LatLng(14.5865, -90.5520)),
        CampusNode(id: 'n3', location: LatLng(14.5870, -90.5520)),
        CampusNode(id: 'n4', location: LatLng(14.5870, -90.5510)),
      ],
      edges: [
        CampusEdge(source: 'n1', target: 'n2', weight: 55.0, type: 'walkway'),
        CampusEdge(source: 'n2', target: 'n3', weight: 55.0, type: 'walkway'),
        CampusEdge(source: 'n3', target: 'n4', weight: 110.0, type: 'walkway'),
      ],
      totalDistance: 220.0,
      estimatedTimeMinutes: 3.0,
      mode: NavigationMode.pedestrian,
      steps: [
        RouteStep(
          instruction: 'Camine hacia el norte sobre el andador',
          distance: 110.0,
          type: 'walkway',
          location: LatLng(14.5860, -90.5520),
        ),
        RouteStep(
          instruction: 'Gire a la derecha hacia el Edificio T-3',
          distance: 110.0,
          type: 'walkway',
          location: LatLng(14.5870, -90.5520),
        ),
      ],
    );
  });

  group('NavigationVoiceNotifier', () {
    test('Announces steps with distance', () {
      final prompts = <String>[];
      final notifier = NavigationVoiceNotifier(onSpeak: prompts.add);

      notifier.announceStep(testRoute.steps.first, 0, 80.0);
      expect(prompts.length, equals(1));
      expect(prompts.first, contains('En 80 metros'));

      notifier.announceOffRoute(20.0);
      expect(prompts.length, equals(2));
      expect(prompts.last, contains('Desviación detectada'));

      notifier.announceArrival('Edificio T-3');
      expect(prompts.length, equals(3));
      expect(prompts.last, contains('Ha llegado a su destino'));
    });
  });

  group('RealtimeNavigationEngine', () {
    test('Starts navigation and generates tracking state', () {
      final prompts = <String>[];
      final engine = RealtimeNavigationEngine(
        onVoicePrompt: prompts.add,
      );

      engine.startNavigation(testRoute);
      expect(engine.isNavigating, isTrue);
      expect(prompts.isNotEmpty, isTrue);

      final state = engine.updatePosition(
        const LatLng(14.5861, -90.5520),
        heading: 0.0,
      );

      expect(state, isNotNull);
      expect(state!.isOffRoute, isFalse);
      expect(state.currentStepIndex, equals(0));
      expect(state.remainingDistance, isPositive);
    });

    test('Advances step when user approaches waypoint', () {
      final engine = RealtimeNavigationEngine();
      engine.startNavigation(testRoute);

      final state = engine.updatePosition(
        const LatLng(14.5870, -90.5520),
      );

      expect(state, isNotNull);
      expect(state!.currentStepIndex, equals(1));
    });

    test('Triggers deviation callback when user leaves path beyond threshold', () {
      CampusRoute? deviatedRoute;
      LatLng? deviatedPoint;

      final engine = RealtimeNavigationEngine(
        deviationThresholdMeters: 15.0,
        onDeviationDetected: (route, loc) {
          deviatedRoute = route;
          deviatedPoint = loc;
        },
      );

      engine.startNavigation(testRoute);

      const farPoint = LatLng(14.5900, -90.5500);
      final state = engine.updatePosition(farPoint);

      expect(state, isNotNull);
      expect(state!.isOffRoute, isTrue);
      expect(deviatedRoute, equals(testRoute));
      expect(deviatedPoint, equals(farPoint));
    });

    test('Triggers destination reached callback on arrival', () {
      var destinationReached = false;
      final engine = RealtimeNavigationEngine(
        destinationArrivalThresholdMeters: 8.0,
        onDestinationReached: () {
          destinationReached = true;
        },
      );

      engine.startNavigation(testRoute);

      final endPoint = testRoute.points.last;
      final state = engine.updatePosition(endPoint);

      expect(state, isNotNull);
      expect(state!.hasArrived, isTrue);
      expect(destinationReached, isTrue);
      expect(engine.hasArrived, isTrue);
    });

    test('Computes ETA according to navigation mode and GPS speed', () {
      const vehicleRoute = CampusRoute(
        points: [
          LatLng(14.5860, -90.5520),
          LatLng(14.5900, -90.5520),
        ],
        nodes: [
          CampusNode(id: 'n1', location: LatLng(14.5860, -90.5520)),
          CampusNode(id: 'n2', location: LatLng(14.5900, -90.5520)),
        ],
        edges: [
          CampusEdge(source: 'n1', target: 'n2', weight: 445.0, type: 'roadway'),
        ],
        totalDistance: 445.0,
        estimatedTimeMinutes: 1.0,
        mode: NavigationMode.vehicle,
      );
      const pedRoute = CampusRoute(
        points: [
          LatLng(14.5860, -90.5520),
          LatLng(14.5900, -90.5520),
        ],
        nodes: [
          CampusNode(id: 'n1', location: LatLng(14.5860, -90.5520)),
          CampusNode(id: 'n2', location: LatLng(14.5900, -90.5520)),
        ],
        edges: [
          CampusEdge(source: 'n1', target: 'n2', weight: 445.0, type: 'walkway'),
        ],
        totalDistance: 445.0,
        estimatedTimeMinutes: 5.5,
        mode: NavigationMode.pedestrian,
      );

      final vehicleEngine = RealtimeNavigationEngine()
        ..startNavigation(vehicleRoute);
      final pedEngine = RealtimeNavigationEngine()..startNavigation(pedRoute);

      final vehicleState =
          vehicleEngine.updatePosition(const LatLng(14.5860, -90.5520));
      final pedState = pedEngine.updatePosition(const LatLng(14.5860, -90.5520));
      final fastPedState = pedEngine.updatePosition(
        const LatLng(14.5860, -90.5520),
        speed: 2.5,
      );

      expect(vehicleState!.remainingDurationSeconds,
          lessThan(pedState!.remainingDurationSeconds));
      expect(fastPedState!.remainingDurationSeconds,
          lessThan(pedState.remainingDurationSeconds));
    });

    test('Applies reroute cooldown and consecutive deviation threshold', () {
      var now = DateTime(2026, 11, 30, 12, 0, 0);
      var deviationCalls = 0;

      final engine = RealtimeNavigationEngine(
        deviationThresholdMeters: 15.0,
        rerouteCooldown: const Duration(seconds: 10),
        consecutiveDeviationsBeforeReroute: 2,
        clock: () => now,
        onDeviationDetected: (_, __) => deviationCalls++,
      );
      engine.startNavigation(testRoute);

      const farPoint = LatLng(14.5900, -90.5500);
      // 1st reading does not trigger because consecutiveDeviationsBeforeReroute == 2
      engine.updatePosition(farPoint);
      expect(deviationCalls, equals(0));

      // 2nd consecutive reading triggers reroute
      engine.updatePosition(farPoint);
      expect(deviationCalls, equals(1));

      // Subsequent readings within cooldown do not trigger
      now = now.add(const Duration(seconds: 4));
      engine.updatePosition(farPoint);
      engine.updatePosition(farPoint);
      expect(deviationCalls, equals(1));

      // Once cooldown elapses and consecutive count is met, triggers again
      now = now.add(const Duration(seconds: 7));
      engine.updatePosition(farPoint);
      expect(deviationCalls, equals(2));
    });

    test('Uses new route immediately when onDeviationDetected calls updateRoute',
        () {
      const rerouted = CampusRoute(
        points: [
          LatLng(14.5900, -90.5500),
          LatLng(14.5905, -90.5500),
        ],
        nodes: [
          CampusNode(id: 'r1', location: LatLng(14.5900, -90.5500)),
          CampusNode(id: 'r2', location: LatLng(14.5905, -90.5500)),
        ],
        edges: [
          CampusEdge(source: 'r1', target: 'r2', weight: 55.0, type: 'walkway'),
        ],
        totalDistance: 55.0,
        estimatedTimeMinutes: 1.0,
        mode: NavigationMode.pedestrian,
      );

      late RealtimeNavigationEngine engine;
      engine = RealtimeNavigationEngine(
        deviationThresholdMeters: 15.0,
        onDeviationDetected: (_, __) {
          engine.updateRoute(rerouted);
        },
      );
      engine.startNavigation(testRoute);

      final state = engine.updatePosition(const LatLng(14.5900, -90.5500));
      expect(state, isNotNull);
      expect(state!.route, equals(rerouted));
      expect(state.isOffRoute, isFalse);
    });
  });

  group('UsacCampusMapController Realtime Navigation Integration', () {
    test('Starts and stops realtime navigation updates', () {
      final controller = UsacCampusMapController();
      controller.startRealtimeNavigation(testRoute);

      expect(controller.isNavigating, isTrue);
      expect(controller.currentRoute, equals(testRoute));

      controller.updateRealtimeUserPosition(
        const LatLng(14.5862, -90.5520),
        heading: 45.0,
      );

      expect(controller.userLocation, isNotNull);
      expect(controller.userHeading, equals(45.0));
      expect(controller.navigationTrackingState, isNotNull);

      controller.stopRealtimeNavigation();
      expect(controller.isNavigating, isFalse);
      expect(controller.navigationTrackingState, isNull);
    });

    test('Custom building origin does not auto-reroute to off-campus GPS location', () {
      final repo = CampusDataRepository()
        ..loadFromJson(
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
                  'floors_count': 1,
                  'entrances': [
                    {
                      'id': 't-3-e0',
                      'name': 'Puerta Principal',
                      'lat': 14.58752,
                      'lng': -90.55310,
                      'nearest_node_id': 'n_t3',
                    },
                  ],
                },
                'geometry': {
                  'type': 'Polygon',
                  'coordinates': [
                    [
                      [-90.5533, 14.5877],
                      [-90.5529, 14.5877],
                      [-90.5529, 14.5873],
                      [-90.5533, 14.5873],
                      [-90.5533, 14.5877],
                    ]
                  ],
                },
              },
              {
                'type': 'Feature',
                'properties': {
                  'id': 's-2',
                  'name': 'Edificio S-2',
                  'code': 'S-2',
                  'category': 'faculty',
                  'floors_count': 1,
                  'entrances': [
                    {
                      'id': 's-2-e0',
                      'name': 'Puerta Norte',
                      'lat': 14.58701,
                      'lng': -90.55011,
                      'nearest_node_id': 'n_s2',
                    },
                  ],
                },
                'geometry': {
                  'type': 'Polygon',
                  'coordinates': [
                    [
                      [-90.5503, 14.5872],
                      [-90.5499, 14.5872],
                      [-90.5499, 14.5868],
                      [-90.5503, 14.5868],
                      [-90.5503, 14.5872],
                    ]
                  ],
                },
              },
            ],
          },
          graphJson: {
            'nodes': [
              {'id': 'n_t3', 'lat': 14.58752, 'lng': -90.55310},
              {'id': 'n_s2', 'lat': 14.58701, 'lng': -90.55011},
            ],
            'edges': [
              {
                'source': 'n_t3',
                'target': 'n_s2',
                'weight': 320.0,
                'type': 'walkway',
              },
            ],
          },
          poisJson: {'buildings': []},
        );

      final controller = UsacCampusMapController(repository: repo);
      // Simulate user GPS far outside USAC campus
      controller.updateUserLocation(const LatLng(14.6349, -90.5069));

      final route = controller.startRouteBetweenBuildings(
        origin: repo.buildingsById['t-3']!,
        destination: repo.buildingsById['s-2']!,
      );

      expect(route, isNotNull);
      expect(controller.currentRoute, isNotNull);
      expect(controller.currentRoute!.nodes.first.id, equals('n_t3'));
      expect(controller.currentRoute!.totalDistance, lessThan(400.0));
    });
  });
}
