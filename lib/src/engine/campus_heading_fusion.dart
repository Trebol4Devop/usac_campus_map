import 'dart:math' as math;

/// Fusión de rumbo entre GPS (preciso cuando el usuario camina o conduce) y
/// magnetómetro/brújula (preciso cuando el usuario está detenido), usando
/// interpolación circular sin saltos alrededor de 0°/360°.
class CampusHeadingFusion {
  final double gpsSpeedThresholdMps;
  final double smoothingAlpha;

  double? _currentHeading;
  bool _isMovingWithGpsHeading = false;

  CampusHeadingFusion({
    this.gpsSpeedThresholdMps = 0.8,
    this.smoothingAlpha = 0.25,
  });

  double? get currentHeading => _currentHeading;

  /// Actualiza el rumbo con datos del receptor GPS. Si la velocidad supera
  /// [gpsSpeedThresholdMps], el rumbo GPS toma prioridad sobre el magnetómetro.
  double? updateFromGps({
    double? gpsHeading,
    double? speedMps,
  }) {
    final hasValidSpeed = speedMps != null &&
        speedMps.isFinite &&
        speedMps >= gpsSpeedThresholdMps;
    final hasValidHeading =
        gpsHeading != null && gpsHeading.isFinite && gpsHeading >= 0.0;

    if (hasValidSpeed && hasValidHeading) {
      _isMovingWithGpsHeading = true;
      _currentHeading = _blendCircular(
        _currentHeading,
        _normalizeDegrees(gpsHeading),
        smoothingAlpha,
      );
    } else {
      _isMovingWithGpsHeading = false;
    }
    return _currentHeading;
  }

  /// Actualiza el rumbo con lecturas del magnetómetro del dispositivo cuando el
  /// usuario está detenido o caminando muy lento.
  double? updateFromCompass(double? compassHeading) {
    if (compassHeading == null || !compassHeading.isFinite) {
      return _currentHeading;
    }
    if (_isMovingWithGpsHeading) {
      return _currentHeading;
    }

    _currentHeading = _blendCircular(
      _currentHeading,
      _normalizeDegrees(compassHeading),
      smoothingAlpha,
    );
    return _currentHeading;
  }

  void reset() {
    _currentHeading = null;
    _isMovingWithGpsHeading = false;
  }

  static double _normalizeDegrees(double deg) {
    final mod = deg % 360.0;
    return mod < 0.0 ? mod + 360.0 : mod;
  }

  static double _blendCircular(double? current, double target, double alpha) {
    if (current == null) return target;
    final cRad = current * math.pi / 180.0;
    final tRad = target * math.pi / 180.0;
    final x = (1.0 - alpha) * math.cos(cRad) + alpha * math.cos(tRad);
    final y = (1.0 - alpha) * math.sin(cRad) + alpha * math.sin(tRad);
    final blended = math.atan2(y, x) * 180.0 / math.pi;
    return _normalizeDegrees(blended);
  }
}
