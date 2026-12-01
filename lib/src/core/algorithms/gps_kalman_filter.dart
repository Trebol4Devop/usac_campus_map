import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Resultado suavizado de una lectura GPS tras aplicar el filtro de Kalman.
class GpsFixResult {
  final LatLng location;
  final double estimatedAccuracyMeters;

  const GpsFixResult({
    required this.location,
    required this.estimatedAccuracyMeters,
  });
}

/// Filtro de Kalman 2D para suavizar lecturas GPS y descartar saltos con
/// precisión degradada (efecto cañón urbano entre edificios del campus).
class GpsKalmanFilter {
  final double maxAccuracyMeters;
  final double minAccuracyMeters;
  final double qMetersPerSecond;

  double? _lat;
  double? _lng;
  double _variance = -1.0;
  DateTime? _lastTimestamp;

  GpsKalmanFilter({
    this.maxAccuracyMeters = 35.0,
    this.minAccuracyMeters = 1.0,
    this.qMetersPerSecond = 3.0,
  });

  bool get hasEstimate => _lat != null && _lng != null && _variance >= 0.0;

  /// Procesa una nueva lectura GPS. Devuelve `null` si la lectura supera
  /// [maxAccuracyMeters] o es inválida, evitando contaminar el estimado.
  GpsFixResult? process({
    required LatLng location,
    required double accuracyMeters,
    required DateTime timestamp,
  }) {
    if (!accuracyMeters.isFinite ||
        accuracyMeters <= 0.0 ||
        accuracyMeters > maxAccuracyMeters) {
      return null;
    }

    final acc = accuracyMeters.clamp(minAccuracyMeters, maxAccuracyMeters);

    if (!hasEstimate || _lastTimestamp == null) {
      _lat = location.latitude;
      _lng = location.longitude;
      _variance = acc * acc;
      _lastTimestamp = timestamp;
      return GpsFixResult(
        location: location,
        estimatedAccuracyMeters: acc,
      );
    }

    final dtMs = timestamp.difference(_lastTimestamp!).inMilliseconds;
    if (dtMs > 0) {
      final dtSeconds = dtMs / 1000.0;
      _variance += dtSeconds * qMetersPerSecond * qMetersPerSecond;
      _lastTimestamp = timestamp;
    }

    final measurementVar = acc * acc;
    final kalmanGain = _variance / (_variance + measurementVar);

    _lat = _lat! + kalmanGain * (location.latitude - _lat!);
    _lng = _lng! + kalmanGain * (location.longitude - _lng!);
    _variance = (1.0 - kalmanGain) * _variance;

    return GpsFixResult(
      location: LatLng(_lat!, _lng!),
      estimatedAccuracyMeters: math.sqrt(_variance),
    );
  }

  void reset() {
    _lat = null;
    _lng = null;
    _variance = -1.0;
    _lastTimestamp = null;
  }
}
