import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Loads locally recorded GPX tracks and renders them as diagnostic polylines.
/// This deliberately does not add them to the campus routing graph.
class GpxPreview {
  GpxPreview._({
    required this.label,
    required this.points,
    required this.displaySegments,
  });

  final String label;
  final List<LatLng> points;
  final List<List<LatLng>> displaySegments;

  static const _tracks = <({String label, String path})>[
    (
      label: '30 dic · 12:00',
      path: 'assets/gpx_zanate/20261230_1200_CiudaddeGuatemala.gpx',
    ),
    (
      label: '30 dic · 12:13',
      path: 'assets/gpx_zanate/20261230_1213_CiudaddeGuatemala.gpx',
    ),
    (
      label: '30 dic · 12:44',
      path: 'assets/gpx_zanate/20261230_1244.gpx',
    ),
  ];

  static Future<List<GpxPreview>> load({List<LatLng>? campusBoundary}) async {
    final tracks = <GpxPreview>[];
    for (final track in _tracks) {
      final points = await _readTrack(track.path);
      if (points.length >= 2) {
        final segments = campusBoundary == null || campusBoundary.length < 3
            ? [points]
            : _clipToBoundary(points, campusBoundary);
        final toleranceMeters = _simplificationTolerance(track.label);
        if (segments.any((segment) => segment.length >= 2)) {
          tracks.add(
            GpxPreview._(
              label: track.label,
              points: points,
              displaySegments: segments
                  .map((segment) =>
                      _simplifyForDisplay(segment, toleranceMeters))
                  .toList(growable: false),
            ),
          );
        }
      }
    }
    return tracks;
  }

  static Future<List<LatLng>> _readTrack(String relativePath) async {
    // Bundled assets work consistently in browsers and native platforms.
    try {
      final xml = await rootBundle.loadString(relativePath);
      return _parseTrackPoints(xml);
    } catch (_) {
      return const [];
    }
  }

  static List<LatLng> _parseTrackPoints(String xml) {
    final points = <LatLng>[];
    final pointPattern = RegExp(
      r'<(?:[A-Za-z0-9_]+:)?trkpt\b([^>]*)>(.*?)</(?:[A-Za-z0-9_]+:)?trkpt\s*>',
      dotAll: true,
    );
    final attributePattern = RegExp(
      "\\b(lat|lon)\\s*=\\s*([\\\"'])([^\\\"']+)\\2",
    );

    for (final match in pointPattern.allMatches(xml)) {
      final attributes = <String, String>{};
      for (final attribute in attributePattern.allMatches(match.group(1)!)) {
        attributes[attribute.group(1)!] = attribute.group(3)!;
      }

      final lat = double.tryParse(attributes['lat'] ?? '');
      final lon = double.tryParse(attributes['lon'] ?? '');
      if (lat == null || lon == null || !lat.isFinite || !lon.isFinite) {
        continue;
      }
      if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
        continue;
      }

      final accuracyMatch = RegExp(
        r'<(?:[A-Za-z0-9_]+:)?horizontal\b[^>]*>([^<]+)</(?:[A-Za-z0-9_]+:)?horizontal\s*>',
      ).firstMatch(match.group(2)!);
      final accuracy = accuracyMatch == null
          ? null
          : double.tryParse(accuracyMatch.group(1)!);
      if (accuracy != null && accuracy > 25) continue;

      points.add(LatLng(lat, lon));
    }
    return points;
  }

  static List<List<LatLng>> _clipToBoundary(
    List<LatLng> points,
    List<LatLng> boundary,
  ) {
    final segments = <List<LatLng>>[];
    var current = <LatLng>[];

    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final inside = _isInsideBoundary(point, boundary);
      if (i == 0) {
        if (inside) current.add(point);
        continue;
      }

      final previous = points[i - 1];
      final previousInside = _isInsideBoundary(previous, boundary);
      if (previousInside != inside) {
        final crossing = _findBoundaryCrossing(previous, point, boundary);
        if (previousInside) {
          if (current.isNotEmpty) current.add(crossing);
          if (current.length >= 2) segments.add(current);
          current = [];
        } else {
          current = [crossing];
        }
      }
      if (inside) current.add(point);
    }
    if (current.length >= 2) segments.add(current);
    return segments;
  }

  static LatLng _findBoundaryCrossing(
    LatLng start,
    LatLng end,
    List<LatLng> boundary,
  ) {
    var low = 0.0;
    var high = 1.0;
    final startInside = _isInsideBoundary(start, boundary);
    for (var i = 0; i < 40; i++) {
      final middle = (low + high) / 2;
      final candidate = LatLng(
        start.latitude + (end.latitude - start.latitude) * middle,
        start.longitude + (end.longitude - start.longitude) * middle,
      );
      if (_isInsideBoundary(candidate, boundary) == startInside) {
        low = middle;
      } else {
        high = middle;
      }
    }
    final fraction = (low + high) / 2;
    return LatLng(
      start.latitude + (end.latitude - start.latitude) * fraction,
      start.longitude + (end.longitude - start.longitude) * fraction,
    );
  }

  static bool _isInsideBoundary(LatLng point, List<LatLng> boundary) {
    var inside = false;
    var previous = boundary.length - 1;
    for (var i = 0; i < boundary.length; i++) {
      final a = boundary[i];
      final b = boundary[previous];
      final crosses =
          (a.latitude > point.latitude) != (b.latitude > point.latitude);
      if (crosses) {
        final intersectionLongitude = (b.longitude - a.longitude) *
                (point.latitude - a.latitude) /
                (b.latitude - a.latitude) +
            a.longitude;
        if (point.longitude < intersectionLongitude) inside = !inside;
      }
      previous = i;
    }
    return inside;
  }

  static double _simplificationTolerance(String label) => 0.0;

  static List<LatLng> _simplifyForDisplay(
    List<LatLng> points,
    double toleranceMeters,
  ) {
    if (toleranceMeters == 0 || points.length <= 2) return points;

    final simplified = _douglasPeucker(points, toleranceMeters);
    return simplified.length >= 2 ? simplified : points;
  }

  static List<LatLng> _douglasPeucker(
      List<LatLng> points, double toleranceMeters) {
    if (points.length <= 2) return points;

    var maxDistance = 0.0;
    var maxIndex = 0;
    for (var i = 1; i < points.length - 1; i++) {
      final distance = _distanceToSegmentMeters(
        points[i],
        points.first,
        points.last,
      );
      if (distance > maxDistance) {
        maxDistance = distance;
        maxIndex = i;
      }
    }

    if (maxDistance <= toleranceMeters) {
      return [points.first, points.last];
    }

    final left =
        _douglasPeucker(points.sublist(0, maxIndex + 1), toleranceMeters);
    final right = _douglasPeucker(points.sublist(maxIndex), toleranceMeters);
    return [...left.take(left.length - 1), ...right];
  }

  static double _distanceToSegmentMeters(
      LatLng point, LatLng start, LatLng end) {
    const metersPerDegree = 111320.0;
    final latitudeRadians = point.latitude * math.pi / 180;
    final scaleX = metersPerDegree * math.cos(latitudeRadians);
    const scaleY = metersPerDegree;
    final dx = (end.longitude - start.longitude) * scaleX;
    final dy = (end.latitude - start.latitude) * scaleY;
    final px = (point.longitude - start.longitude) * scaleX;
    final py = (point.latitude - start.latitude) * scaleY;
    final segmentLengthSquared = dx * dx + dy * dy;
    if (segmentLengthSquared == 0) return math.sqrt(px * px + py * py);

    final t = ((px * dx + py * dy) / segmentLengthSquared).clamp(0.0, 1.0);
    final nearestX = dx * t;
    final nearestY = dy * t;
    final diffX = px - nearestX;
    final diffY = py - nearestY;
    return math.sqrt(diffX * diffX + diffY * diffY);
  }

  static Future<Map<String, List<List<LatLng>>>> loadTestGraphRoutes() async {
    final xml = await rootBundle.loadString(
      'assets/graph/campus_gpx_test_graph.json',
    );
    final graph = jsonDecode(xml) as Map<String, dynamic>;
    final nodeMaps = (graph['nodes'] as List).cast<Map<String, dynamic>>();
    final nodesById = <String, LatLng>{
      for (final node in nodeMaps)
        node['id'] as String: LatLng(
          (node['lat'] as num).toDouble(),
          (node['lng'] as num).toDouble(),
        ),
    };
    final edgeMaps = (graph['edges'] as List).cast<Map<String, dynamic>>();
    final tracks = <String, List<List<LatLng>>>{};

    for (final report
        in (graph['report'] as List).cast<Map<String, dynamic>>()) {
      final filename = report['track'] as String;
      final label = _labelForFilename(filename);
      final prefix = 'gpx_${_safeFilename(filename)}_s${report['segment']}';
      final trackEdges = edgeMaps.where((edge) {
        final source = edge['source'] as String;
        final target = edge['target'] as String;
        return source.startsWith(prefix) || target.startsWith(prefix);
      }).toList(growable: false);
      final adjacency = <String, List<String>>{};
      for (final edge in trackEdges) {
        final source = edge['source'] as String;
        final target = edge['target'] as String;
        adjacency.putIfAbsent(source, () => []).add(target);
        adjacency.putIfAbsent(target, () => []).add(source);
      }

      final visited = <String>{};
      final lines = <List<LatLng>>[];
      for (final entry in adjacency.entries) {
        if (visited.contains(entry.key)) continue;
        final component = <String>[];
        final queue = <String>[entry.key];
        visited.add(entry.key);
        while (queue.isNotEmpty) {
          final current = queue.removeLast();
          component.add(current);
          for (final next in adjacency[current] ?? const <String>[]) {
            if (visited.add(next)) queue.add(next);
          }
        }

        final componentEdges = trackEdges.where((edge) {
          final source = edge['source'] as String;
          final target = edge['target'] as String;
          return component.contains(source) && component.contains(target);
        }).toList(growable: false);
        final degree = <String, int>{};
        for (final edge in componentEdges) {
          final source = edge['source'] as String;
          final target = edge['target'] as String;
          degree.update(source, (value) => value + 1, ifAbsent: () => 1);
          degree.update(target, (value) => value + 1, ifAbsent: () => 1);
        }
        if (componentEdges.isEmpty) continue;

        var current = component.firstWhere(
          (id) => degree[id] == 1,
          orElse: () => component.first,
        );
        final line = <LatLng>[];
        String? previous;
        while (true) {
          final location = nodesById[current];
          if (location != null) line.add(location);
          final next = (adjacency[current] ?? const <String>[])
              .where((id) => id != previous)
              .firstOrNull;
          if (next == null) break;
          previous = current;
          current = next;

          if (line.length > component.length + 1) {
            break;
          }
        }
        if (line.length >= 2) lines.add(line);
      }
      tracks[label] = lines;
    }
    return tracks;
  }

  static String _safeFilename(String filename) =>
      filename.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');

  static String _labelForFilename(String filename) => switch (filename) {
        '20261230_1200_CiudaddeGuatemala.gpx' => '30 dic · 12:00',
        '20261230_1213_CiudaddeGuatemala.gpx' => '30 dic · 12:13',
        _ => '30 dic · 12:44',
      };

  static const colors = <Color>[
    Color(0xFFE53935),
    Color(0xFF1E88E5),
    Color(0xFF8E24AA),
    Color(0xFF00897B),
    Color(0xFFF9A825),
  ];

  static List<Widget> layers(
    List<GpxPreview> tracks, {
    required Set<String> visibleTrackLabels,
  }) {
    return [
      for (var i = 0; i < tracks.length; i++)
        if (visibleTrackLabels.contains(tracks[i].label))
          PolylineLayer(
            polylines: [
              for (final segment in tracks[i].displaySegments)
                if (segment.length >= 2)
                  Polyline(
                    points: segment,
                    color: colors[i % colors.length],
                    strokeWidth: 4,
                    borderColor: const Color(0xCCFFFFFF),
                    borderStrokeWidth: 1.5,
                  ),
            ],
          ),
    ];
  }

  static List<Widget> testGraphLayers(
    Map<String, List<List<LatLng>>> graphRoutes, {
    required Set<String> visibleTrackLabels,
  }) {
    final layers = <Widget>[];
    final trackLabels = graphRoutes.keys.toList(growable: false);
    for (var i = 0; i < trackLabels.length; i++) {
      final label = trackLabels[i];
      if (!visibleTrackLabels.contains(label)) continue;
      for (final points in graphRoutes[label] ?? const <List<LatLng>>[]) {
        if (points.length < 2) continue;
        layers.add(
          PolylineLayer(
            polylines: [
              Polyline(
                points: points,
                color: colors[i % colors.length].withValues(alpha: 0.9),
                strokeWidth: 2,
                borderColor: const Color(0xFFFFFFFF),
                borderStrokeWidth: 0.8,
              ),
            ],
          ),
        );
      }
    }
    return layers;
  }
}
