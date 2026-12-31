import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

class Point {
  const Point(this.lat, this.lng);
  final double lat;
  final double lng;
}

void main() {
  final root = Directory.current.parent.path;
  final graphPath =
      '$root${Platform.pathSeparator}assets${Platform.pathSeparator}graph${Platform.pathSeparator}campus_graph.json';
  final overridesPath =
      '$root${Platform.pathSeparator}assets${Platform.pathSeparator}graph${Platform.pathSeparator}campus_graph_overrides.json';
  final boundaryPath =
      '$root${Platform.pathSeparator}assets${Platform.pathSeparator}geojson${Platform.pathSeparator}usac_boundary.geojson';
  final tracksDir = Directory(
      '${Directory.current.path}${Platform.pathSeparator}assets${Platform.pathSeparator}gpx_zanate');
  final outputPath =
      '${Directory.current.path}${Platform.pathSeparator}assets${Platform.pathSeparator}graph${Platform.pathSeparator}campus_gpx_test_graph.json';

  final baseGraph =
      jsonDecode(File(graphPath).readAsStringSync()) as Map<String, dynamic>;
  final baseOverrides = jsonDecode(File(overridesPath).readAsStringSync())
      as Map<String, dynamic>;
  final boundaryJson =
      jsonDecode(File(boundaryPath).readAsStringSync()) as Map<String, dynamic>;
  final boundaryFeature =
      (boundaryJson['features'] as List).first as Map<String, dynamic>;
  final geometry = boundaryFeature['geometry'] as Map<String, dynamic>;
  final ring = ((geometry['coordinates'] as List).first as List)
      .map((value) => Point(
            ((value as List)[1] as num).toDouble(),
            (value[0] as num).toDouble(),
          ))
      .toList(growable: false);

  final nodes = <String, Map<String, dynamic>>{};
  for (final value in baseGraph['nodes'] as List) {
    final node = value as Map<String, dynamic>;
    nodes[node['id'] as String] = Map<String, dynamic>.from(node);
  }
  for (final value in baseOverrides['nodes'] as List) {
    final node = value as Map<String, dynamic>;
    nodes[node['id'] as String] = Map<String, dynamic>.from(node);
  }

  final edges = <Map<String, dynamic>>[];

  final report = <Map<String, dynamic>>[];
  final files = tracksDir
      .listSync()
      .whereType<File>()
      .where((file) => file.path.toLowerCase().endsWith('.gpx'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    final points = _parseTrack(file.readAsStringSync());
    final clipped = _clipToBoundary(points, ring);

    var addedSegmentCount = 0;
    var skippedSegmentCount = 0;

    for (var segmentIndex = 0; segmentIndex < clipped.length; segmentIndex++) {
      const toleranceMeters = 0.0;
      final segment = toleranceMeters == 0
          ? clipped[segmentIndex]
          : _simplify(clipped[segmentIndex], toleranceMeters);
      if (segment.length < 2) continue;

      final prefix =
          'gpx_${_safeName(file.uri.pathSegments.last)}_s$segmentIndex';
      final startNodeId = '${prefix}_start';
      final endNodeId = '${prefix}_end';

      nodes[startNodeId] = _nodeJson(startNodeId, segment.first);
      nodes[endNodeId] = _nodeJson(endNodeId, segment.last);

      final pathNodeIds = <String>[startNodeId];

      final detailedSegment = _densify(segment, 35.0);
      for (var i = 1; i < detailedSegment.length - 1; i++) {
        final id = '${prefix}_p$i';
        nodes[id] = _nodeJson(id, detailedSegment[i]);
        pathNodeIds.add(id);
      }

      if (endNodeId != pathNodeIds.last) pathNodeIds.add(endNodeId);

      final newEdges = <Map<String, dynamic>>[];
      final segmentNodeIds = <String>{};
      var valid = true;
      var rejectedEdgeMeters = 0.0;
      for (var i = 0; i < pathNodeIds.length - 1; i++) {
        final source = pathNodeIds[i];
        final target = pathNodeIds[i + 1];
        if (source == target) {
          valid = false;
          break;
        }
        segmentNodeIds.add(source);
        segmentNodeIds.add(target);
        final distance = _haversine(
            _pointFromNode(nodes[source]!), _pointFromNode(nodes[target]!));
        if (!distance.isFinite || distance > 80) {
          valid = false;
          rejectedEdgeMeters = distance;
          break;
        }
        if (distance < 0.2) continue;
        newEdges.add({
          'source': source,
          'target': target,
          'weight': double.parse(distance.toStringAsFixed(2)),
          'type': 'walkway',
          'bidirectional': true,
        });
      }

      if (!valid) {
        skippedSegmentCount++;
        report.add({
          'track': file.uri.pathSegments.last,
          'segment': segmentIndex,
          'status': 'review_required',
          'insidePoints': clipped[segmentIndex].length,
          'simplifiedPoints': segment.length,
          'graphPoints': detailedSegment.length,
          'maximumGeneratedEdgeMeters': 80,
          'rejectedEdgeMeters':
              double.parse(rejectedEdgeMeters.toStringAsFixed(1)),
          'segmentNodes': segmentNodeIds.length,
        });
        continue;
      }

      edges.addAll(newEdges);

      addedSegmentCount++;
      report.add({
        'track': file.uri.pathSegments.last,
        'segment': segmentIndex,
        'status': 'added_to_test_graph',
        'insidePoints': clipped[segmentIndex].length,
        'simplifiedPoints': segment.length,
        'graphPoints': detailedSegment.length,
        'newEdges': newEdges.length,
        'segmentNodes': segmentNodeIds.length,
      });
    }

    stdout.writeln(
      '${file.uri.pathSegments.last}: raw=${points.length}, inside=${clipped.fold<int>(0, (n, s) => n + s.length)}, added=$addedSegmentCount, needsReview=$skippedSegmentCount',
    );
  }

  final result = {
    'description':
        'Experimental pedestrian graph generated from campus GPX tracks; not used by the app routing engine.',
    'source': 'example/assets/gpx_zanate',
    'nodes': nodes.values.toList(),
    'edges': edges,
    'report': report,
  };
  File(outputPath)
      .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(result));
  stdout.writeln(
      'Wrote ${nodes.length} total nodes and ${edges.length} GPX test edges to $outputPath');
}

List<Point> _parseTrack(String xml) {
  final pointPattern = RegExp(
    r'<(?:[A-Za-z0-9_]+:)?trkpt\b([^>]*)>(.*?)</(?:[A-Za-z0-9_]+:)?trkpt\s*>',
    dotAll: true,
  );
  final attributePattern =
      RegExp("\\b(lat|lon)\\s*=\\s*([\\\"'])([^\\\"']+)\\2");
  final points = <Point>[];
  for (final match in pointPattern.allMatches(xml)) {
    final attributes = <String, String>{};
    for (final attribute in attributePattern.allMatches(match.group(1)!)) {
      attributes[attribute.group(1)!] = attribute.group(3)!;
    }
    final lat = double.tryParse(attributes['lat'] ?? '');
    final lon = double.tryParse(attributes['lon'] ?? '');
    if (lat == null || lon == null || !lat.isFinite || !lon.isFinite) continue;
    final accuracyMatch = RegExp(
      r'<(?:[A-Za-z0-9_]+:)?horizontal\b[^>]*>([^<]+)</(?:[A-Za-z0-9_]+:)?horizontal\s*>',
    ).firstMatch(match.group(2)!);
    final accuracy =
        accuracyMatch == null ? null : double.tryParse(accuracyMatch.group(1)!);
    if (accuracy != null && accuracy > 25) continue;
    points.add(Point(lat, lon));
  }
  return points;
}

List<List<Point>> _clipToBoundary(List<Point> points, List<Point> boundary) {
  final segments = <List<Point>>[];
  var current = <Point>[];
  for (var i = 0; i < points.length; i++) {
    final point = points[i];
    final inside = _isInside(point, boundary);
    if (i == 0) {
      if (inside) current.add(point);
      continue;
    }

    final previous = points[i - 1];
    final previousInside = _isInside(previous, boundary);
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

Point _findBoundaryCrossing(Point start, Point end, List<Point> boundary) {
  var low = 0.0;
  var high = 1.0;
  final startInside = _isInside(start, boundary);
  for (var i = 0; i < 40; i++) {
    final middle = (low + high) / 2;
    final candidate = Point(
      start.lat + (end.lat - start.lat) * middle,
      start.lng + (end.lng - start.lng) * middle,
    );
    if (_isInside(candidate, boundary) == startInside) {
      low = middle;
    } else {
      high = middle;
    }
  }
  final fraction = (low + high) / 2;
  return Point(
    start.lat + (end.lat - start.lat) * fraction,
    start.lng + (end.lng - start.lng) * fraction,
  );
}

bool _isInside(Point point, List<Point> ring) {
  var inside = false;
  var previous = ring.length - 1;
  for (var i = 0; i < ring.length; i++) {
    final a = ring[i];
    final b = ring[previous];
    if ((a.lat > point.lat) != (b.lat > point.lat)) {
      final intersection =
          (b.lng - a.lng) * (point.lat - a.lat) / (b.lat - a.lat) + a.lng;
      if (point.lng < intersection) inside = !inside;
    }
    previous = i;
  }
  return inside;
}

List<Point> _densify(List<Point> points, double maxDistanceMeters) {
  if (points.length < 2) return points;
  final result = <Point>[points.first];
  for (var i = 0; i < points.length - 1; i++) {
    final start = points[i];
    final end = points[i + 1];
    final distance = _haversine(start, end);
    final divisions = (distance / maxDistanceMeters).ceil();
    for (var part = 1; part < divisions; part++) {
      final fraction = part / divisions;
      result.add(
        Point(
          start.lat + (end.lat - start.lat) * fraction,
          start.lng + (end.lng - start.lng) * fraction,
        ),
      );
    }
    result.add(end);
  }
  return result;
}

List<Point> _simplify(List<Point> points, double toleranceMeters) {
  if (points.length <= 2) return points;
  var maxDistance = 0.0;
  var maxIndex = 0;
  for (var i = 1; i < points.length - 1; i++) {
    final distance = _distanceToSegment(points[i], points.first, points.last);
    if (distance > maxDistance) {
      maxDistance = distance;
      maxIndex = i;
    }
  }
  if (maxDistance <= toleranceMeters) return [points.first, points.last];
  final left = _simplify(points.sublist(0, maxIndex + 1), toleranceMeters);
  final right = _simplify(points.sublist(maxIndex), toleranceMeters);
  return [...left.take(left.length - 1), ...right];
}

double _distanceToSegment(Point point, Point start, Point end) {
  const metersPerDegree = 111320.0;
  final scaleX = metersPerDegree * math.cos(point.lat * math.pi / 180);
  const scaleY = metersPerDegree;
  final dx = (end.lng - start.lng) * scaleX;
  final dy = (end.lat - start.lat) * scaleY;
  final px = (point.lng - start.lng) * scaleX;
  final py = (point.lat - start.lat) * scaleY;
  final length2 = dx * dx + dy * dy;
  if (length2 == 0) return math.sqrt(px * px + py * py);
  final t = ((px * dx + py * dy) / length2).clamp(0.0, 1.0);
  final ox = px - dx * t;
  final oy = py - dy * t;
  return math.sqrt(ox * ox + oy * oy);
}

Map<String, dynamic> _nodeJson(String id, Point point) => {
      'id': id,
      'lat': point.lat,
      'lng': point.lng,
    };

Point _pointFromNode(Map<String, dynamic> node) => Point(
      (node['lat'] as num).toDouble(),
      (node['lng'] as num).toDouble(),
    );

double _haversine(Point a, Point b) {
  const radius = 6371000.0;
  final lat1 = a.lat * math.pi / 180;
  final lat2 = b.lat * math.pi / 180;
  final dLat = (b.lat - a.lat) * math.pi / 180;
  final dLng = (b.lng - a.lng) * math.pi / 180;
  final sinLat = math.sin(dLat / 2);
  final sinLng = math.sin(dLng / 2);
  final h = sinLat * sinLat + math.cos(lat1) * math.cos(lat2) * sinLng * sinLng;
  return radius * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
}

String _safeName(String value) =>
    value.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
