import 'package:latlong2/latlong.dart' hide DistanceCalculator;
import '../core/algorithms/snap_to_path.dart';
import '../core/utils/distance_calculator.dart';
import '../models/campus_route.dart';
import '../models/navigation_mode.dart';
import '../models/navigation_tracking_state.dart';
import 'navigation_voice_notifier.dart';

class RealtimeNavigationEngine {
  final double deviationThresholdMeters;
  final double stepArrivalThresholdMeters;
  final double destinationArrivalThresholdMeters;
  final Duration rerouteCooldown;
  final int consecutiveDeviationsBeforeReroute;
  final DateTime Function() _clock;

  final void Function(CampusRoute oldRoute, LatLng currentLocation)?
      onDeviationDetected;
  final void Function(String prompt)? onVoicePrompt;
  final void Function()? onDestinationReached;
  final void Function(NavigationTrackingState state)? onStateUpdated;

  late final NavigationVoiceNotifier _voiceNotifier;

  CampusRoute? _activeRoute;
  int _currentStepIndex = 0;
  bool _isNavigating = false;
  bool _hasArrived = false;
  int _consecutiveOffRouteCount = 0;
  DateTime? _lastRerouteAt;
  NavigationTrackingState? _currentState;

  RealtimeNavigationEngine({
    this.deviationThresholdMeters = 15.0,
    this.stepArrivalThresholdMeters = 10.0,
    this.destinationArrivalThresholdMeters = 8.0,
    this.rerouteCooldown = const Duration(seconds: 6),
    this.consecutiveDeviationsBeforeReroute = 1,
    DateTime Function()? clock,
    this.onDeviationDetected,
    this.onVoicePrompt,
    this.onDestinationReached,
    this.onStateUpdated,
  }) : _clock = clock ?? DateTime.now {
    _voiceNotifier = NavigationVoiceNotifier(onSpeak: onVoicePrompt);
  }

  bool get isNavigating => _isNavigating;
  bool get hasArrived => _hasArrived;
  CampusRoute? get activeRoute => _activeRoute;
  NavigationTrackingState? get currentState => _currentState;

  void startNavigation(CampusRoute route) {
    _activeRoute = route;
    _currentStepIndex = 0;
    _isNavigating = true;
    _hasArrived = false;
    _consecutiveOffRouteCount = 0;
    _lastRerouteAt = null;
    _voiceNotifier.reset();

    if (route.steps.isNotEmpty) {
      _voiceNotifier.announceStep(
        route.steps.first,
        0,
        route.steps.first.distance,
      );
    }
  }

  void stopNavigation() {
    _isNavigating = false;
    _activeRoute = null;
    _currentState = null;
    _consecutiveOffRouteCount = 0;
    _lastRerouteAt = null;
    _voiceNotifier.reset();
  }

  void updateRoute(CampusRoute newRoute) {
    _activeRoute = newRoute;
    _currentStepIndex = 0;
    _hasArrived = false;
    _consecutiveOffRouteCount = 0;
    _voiceNotifier.announceRerouting();
    if (newRoute.steps.isNotEmpty) {
      _voiceNotifier.announceStep(
        newRoute.steps.first,
        0,
        newRoute.steps.first.distance,
      );
    }
  }

  NavigationTrackingState? updatePosition(
    LatLng rawPosition, {
    double? heading,
    double? speed,
  }) {
    if (!_isNavigating || _activeRoute == null) return null;

    final route = _activeRoute!;
    if (route.points.isEmpty) return null;

    final destination = route.points.last;
    final distToDestination = DistanceCalculator.haversineDistance(
      rawPosition,
      destination,
    );

    if (distToDestination <= destinationArrivalThresholdMeters && !_hasArrived) {
      return _completeArrival(route, rawPosition, destination, heading);
    }

    var effectiveRoute = route;
    var snapResult = SnapToPath.snapPoint(
      rawPosition,
      _buildRouteSegments(effectiveRoute),
      maxRadiusMeters: deviationThresholdMeters,
    );

    var isOffRoute = !snapResult.isSnapped;
    var offRouteDistance = snapResult.distanceMeters;

    if (isOffRoute) {
      _consecutiveOffRouteCount++;
      final now = _clock();
      final cooldownElapsed = _lastRerouteAt == null ||
          now.difference(_lastRerouteAt!) >= rerouteCooldown;

      if (_consecutiveOffRouteCount >= consecutiveDeviationsBeforeReroute &&
          cooldownElapsed) {
        _lastRerouteAt = now;
        _consecutiveOffRouteCount = 0;
        _voiceNotifier.announceOffRoute(offRouteDistance);
        onDeviationDetected?.call(route, rawPosition);

        // Si onDeviationDetected actualizó la ruta sincrónicamente, usarla.
        if (_activeRoute != null && !identical(_activeRoute, route)) {
          effectiveRoute = _activeRoute!;
          if (effectiveRoute.points.isEmpty) return null;
          snapResult = SnapToPath.snapPoint(
            rawPosition,
            _buildRouteSegments(effectiveRoute),
            maxRadiusMeters: deviationThresholdMeters,
          );
          isOffRoute = !snapResult.isSnapped;
          offRouteDistance = snapResult.distanceMeters;
        }
      }
    } else {
      _consecutiveOffRouteCount = 0;
    }

    final effectiveSnapped = snapResult.point;

    _advanceStepIfNeeded(effectiveSnapped, effectiveRoute);

    final distanceToNext = _calculateDistanceToNextStep(
      effectiveSnapped,
      effectiveRoute,
      _currentStepIndex,
    );
    final remainingDist = _calculateRemainingDistance(
      effectiveSnapped,
      effectiveRoute,
    );
    final effectiveSpeedMps =
        _resolveEffectiveSpeedMps(effectiveRoute.mode, speed);
    final remainingSeconds =
        remainingDist <= 0.0 ? 0 : (remainingDist / effectiveSpeedMps).round();

    if (!_hasArrived && _currentStepIndex < effectiveRoute.steps.length) {
      _voiceNotifier.announceStep(
        effectiveRoute.steps[_currentStepIndex],
        _currentStepIndex,
        distanceToNext,
      );
    }

    final newState = NavigationTrackingState(
      route: effectiveRoute,
      rawPosition: rawPosition,
      snappedPosition: effectiveSnapped,
      currentStepIndex: _currentStepIndex,
      distanceToNextStep: distanceToNext,
      remainingDistance: remainingDist,
      remainingDurationSeconds: remainingSeconds,
      isOffRoute: isOffRoute,
      offRouteDistance: offRouteDistance,
      userHeading: heading,
      hasArrived: _hasArrived,
    );

    _currentState = newState;
    onStateUpdated?.call(newState);
    return newState;
  }

  NavigationTrackingState _completeArrival(
    CampusRoute route,
    LatLng rawPosition,
    LatLng destination,
    double? heading,
  ) {
    _hasArrived = true;
    _consecutiveOffRouteCount = 0;
    _voiceNotifier.announceArrival('su destino');
    onDestinationReached?.call();

    final arrivalState = NavigationTrackingState(
      route: route,
      rawPosition: rawPosition,
      snappedPosition: destination,
      currentStepIndex: route.steps.isNotEmpty ? route.steps.length - 1 : 0,
      distanceToNextStep: 0.0,
      remainingDistance: 0.0,
      remainingDurationSeconds: 0,
      isOffRoute: false,
      offRouteDistance: 0.0,
      userHeading: heading,
      hasArrived: true,
    );
    _currentState = arrivalState;
    onStateUpdated?.call(arrivalState);
    return arrivalState;
  }

  List<PathSegment> _buildRouteSegments(CampusRoute route) {
    final segments = <PathSegment>[];
    for (var i = 0; i < route.points.length - 1; i++) {
      segments.add(
        PathSegment(start: route.points[i], end: route.points[i + 1]),
      );
    }
    return segments;
  }

  double _resolveEffectiveSpeedMps(NavigationMode mode, double? speed) {
    final defaultSpeed = switch (mode) {
      NavigationMode.vehicle => 8.33,
      NavigationMode.accessible => 1.0,
      NavigationMode.pedestrian || NavigationMode.covered => 1.33,
    };

    if (speed == null || !speed.isFinite) {
      return defaultSpeed;
    }

    final (minSpeed, maxSpeed) = switch (mode) {
      NavigationMode.vehicle => (1.5, 25.0),
      NavigationMode.accessible ||
      NavigationMode.pedestrian ||
      NavigationMode.covered =>
        (0.4, 3.5),
    };

    if (speed < minSpeed || speed > maxSpeed) {
      return defaultSpeed;
    }

    return 0.7 * speed + 0.3 * defaultSpeed;
  }

  void _advanceStepIfNeeded(LatLng snapped, CampusRoute route) {
    if (_currentStepIndex >= route.steps.length - 1) return;

    final nextStep = route.steps[_currentStepIndex + 1];
    final distanceToStep = DistanceCalculator.haversineDistance(
      snapped,
      nextStep.location,
    );

    if (distanceToStep <= stepArrivalThresholdMeters) {
      _currentStepIndex++;
    }
  }

  double _calculateDistanceToNextStep(
    LatLng snapped,
    CampusRoute route,
    int stepIndex,
  ) {
    if (route.steps.isEmpty || stepIndex >= route.steps.length) {
      return 0.0;
    }
    return DistanceCalculator.haversineDistance(
      snapped,
      route.steps[stepIndex].location,
    );
  }

  double _calculateRemainingDistance(LatLng snapped, CampusRoute route) {
    if (route.points.isEmpty) return 0.0;
    if (route.points.length == 1) {
      return DistanceCalculator.haversineDistance(snapped, route.points.first);
    }

    var closestSegmentIndex = 0;
    var minDistance = double.infinity;

    for (var i = 0; i < route.points.length - 1; i++) {
      final segStart = route.points[i];
      final segEnd = route.points[i + 1];
      final segSnap = SnapToPath.snapPoint(
        snapped,
        [PathSegment(start: segStart, end: segEnd)],
        maxRadiusMeters: double.infinity,
      );
      if (segSnap.distanceMeters < minDistance) {
        minDistance = segSnap.distanceMeters;
        closestSegmentIndex = i;
      }
    }

    var total = DistanceCalculator.haversineDistance(
      snapped,
      route.points[closestSegmentIndex + 1],
    );

    for (var i = closestSegmentIndex + 1; i < route.points.length - 1; i++) {
      total += DistanceCalculator.haversineDistance(
        route.points[i],
        route.points[i + 1],
      );
    }

    return total;
  }
}
