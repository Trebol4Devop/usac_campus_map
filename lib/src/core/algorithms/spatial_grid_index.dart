import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Índice espacial ligero basado en grilla uniforme para consultas rápidas por
/// radio y vecino más cercano sobre puntos y segmentos geográficos.
class SpatialGridIndex<T> {
  final double cellSizeDegrees;
  final Map<(int, int), List<T>> _cells = {};
  final List<T> _allItems = [];

  SpatialGridIndex({this.cellSizeDegrees = 0.0005})
      : assert(cellSizeDegrees > 0, 'cellSizeDegrees debe ser positivo');

  int get itemCount => _allItems.length;

  int _rowFor(double latitude) => (latitude / cellSizeDegrees).floor();

  int _colFor(double longitude) => (longitude / cellSizeDegrees).floor();

  /// Inserta un elemento puntual en la celda correspondiente a [point].
  void insertPoint(LatLng point, T item) {
    _allItems.add(item);
    final key = (_rowFor(point.latitude), _colFor(point.longitude));
    _cells.putIfAbsent(key, () => []).add(item);
  }

  /// Inserta un segmento en todas las celdas cubiertas por su caja delimitadora.
  void insertSegment(LatLng start, LatLng end, T item) {
    _allItems.add(item);
    final minLat = math.min(start.latitude, end.latitude);
    final maxLat = math.max(start.latitude, end.latitude);
    final minLng = math.min(start.longitude, end.longitude);
    final maxLng = math.max(start.longitude, end.longitude);

    final minRow = _rowFor(minLat);
    final maxRow = _rowFor(maxLat);
    final minCol = _colFor(minLng);
    final maxCol = _colFor(maxLng);

    for (var r = minRow; r <= maxRow; r++) {
      for (var c = minCol; c <= maxCol; c++) {
        _cells.putIfAbsent((r, c), () => []).add(item);
      }
    }
  }

  /// Devuelve los elementos candidatos cuyas celdas intersectan la ventana
  /// conservadora de [radiusMeters] alrededor de [center].
  List<T> queryRadius(LatLng center, double radiusMeters) {
    if (_allItems.isEmpty) return const [];
    if (!radiusMeters.isFinite) {
      return List<T>.unmodifiable(_allItems);
    }

    final effectiveRadius = radiusMeters < 0.0 ? 0.0 : radiusMeters;
    final latDelta = effectiveRadius / 110500.0;
    final worstLat = (center.latitude.abs() + latDelta).clamp(0.0, 89.5);
    final cosLat = math.cos(worstLat * math.pi / 180.0).clamp(0.05, 1.0);
    final lngDelta = effectiveRadius / (110500.0 * cosLat);

    final minRow = _rowFor(center.latitude - latDelta);
    final maxRow = _rowFor(center.latitude + latDelta);
    final minCol = _colFor(center.longitude - lngDelta);
    final maxCol = _colFor(center.longitude + lngDelta);

    final seen = <T>{};
    for (var r = minRow; r <= maxRow; r++) {
      for (var c = minCol; c <= maxCol; c++) {
        final bucket = _cells[(r, c)];
        if (bucket != null) {
          seen.addAll(bucket);
        }
      }
    }

    return seen.toList(growable: false);
  }

  /// Busca el elemento más cercano a [target] expandiendo el radio de búsqueda
  /// de manera progresiva y verificando cobertura exacta con el mejor radio.
  T? findNearest({
    required LatLng target,
    required double Function(T item) distanceOf,
    double initialRadiusMeters = 80.0,
    int maxExpansions = 6,
  }) {
    if (_allItems.isEmpty) return null;

    var radius = initialRadiusMeters;
    List<T> candidates = const [];

    for (var i = 0; i <= maxExpansions; i++) {
      candidates = queryRadius(target, radius);
      if (candidates.isNotEmpty) {
        break;
      }
      radius *= 2.0;
    }

    if (candidates.isEmpty) {
      candidates = _allItems;
    }

    T? bestItem;
    var bestDistance = double.infinity;
    for (final item in candidates) {
      final d = distanceOf(item);
      if (d < bestDistance) {
        bestDistance = d;
        bestItem = item;
      }
    }

    // Garantía exacta: si el mejor candidato hallado en la caja está más lejos
    // que el radio actual, reconsultar con bestDistance cubre esquinas.
    if (bestDistance.isFinite && bestDistance > radius) {
      final expanded = queryRadius(target, bestDistance);
      for (final item in expanded) {
        final d = distanceOf(item);
        if (d < bestDistance) {
          bestDistance = d;
          bestItem = item;
        }
      }
    }

    return bestItem;
  }
}
