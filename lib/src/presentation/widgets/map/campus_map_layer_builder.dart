import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide DistanceCalculator;

import '../../../core/utils/distance_calculator.dart';
import '../../../engine/campus_community_repository.dart';
import '../../../models/campus_building.dart';
import '../../../models/campus_incident.dart';
import '../../../models/campus_poi.dart';
import '../../../models/campus_route.dart';
import '../../../models/campus_tile_config.dart';
import '../../themes/usac_map_theme.dart';
import '../campus_category_bar.dart';
import '../campus_map_pin.dart';
import '../campus_place_card.dart';
import 'campus_responsive.dart';

/// Constructor puro de capas cartográficas (lugares filtrados, polígonos,
/// polilíneas de ruta y marcadores) desacoplado del árbol de estado de
/// `UsacCampusMap` para facilitar la memoización.
class CampusMapLayerBuilder {
  const CampusMapLayerBuilder._();

  static List<CampusPlaceItem> buildFilteredPlaces({
    required List<CampusBuilding> buildings,
    required List<CampusPoi> allPois,
    required Map<String, CampusBuilding> buildingsById,
    required CampusCommunityRepository communityRepository,
    required LatLng? userLocation,
    required CampusCategoryItem? activeCategory,
    required bool showParkingAndAccessLayer,
  }) {
    final items = <CampusPlaceItem>[];
    final addedIds = <String>{};

    bool matchesFilter(String category) {
      if (activeCategory != null) {
        return activeCategory.matches(category);
      }
      if (showParkingAndAccessLayer) {
        final c = category.toLowerCase();
        return c == 'parking' || c == 'garitas';
      }
      return true;
    }

    for (final b in buildings) {
      if (!matchesFilter(b.category)) continue;
      addedIds.add(b.id);
      items.add(
        CampusPlaceItem(
          id: b.id,
          name: b.name,
          code: b.code,
          category: b.category,
          location: b.center,
          building: b,
          distanceMeters: userLocation != null
              ? DistanceCalculator.haversineDistance(userLocation, b.center)
              : null,
          rating: communityRepository.getAggregate(b.id, category: b.category),
        ),
      );
    }

    if (activeCategory != null || showParkingAndAccessLayer) {
      for (final poi in allPois) {
        if (addedIds.contains(poi.id)) continue;
        if (!matchesFilter(poi.category)) continue;
        final parent = buildingsById[poi.buildingId];
        final loc = poi.location ?? parent?.center;
        if (loc == null) continue;
        addedIds.add(poi.id);
        items.add(
          CampusPlaceItem(
            id: poi.id,
            name: poi.name,
            code: poi.code,
            category: poi.category,
            location: loc,
            building: parent,
            poi: poi,
            distanceMeters: userLocation != null
                ? DistanceCalculator.haversineDistance(userLocation, loc)
                : null,
            rating: communityRepository.getAggregate(
              poi.id,
              category: poi.category,
            ),
          ),
        );
      }
    }

    if (userLocation != null) {
      items.sort(
        (a, b) => (a.distanceMeters ?? 0).compareTo(b.distanceMeters ?? 0),
      );
    }

    return items;
  }

  static int _layerPriority(CampusBuilding b) {
    switch (b.category.toLowerCase()) {
      case 'green_area':
      case 'garden':
      case 'park':
      case 'parking':
      case 'sports':
        return 0;
      default:
        return 1;
    }
  }

  static double _polygonArea(List<LatLng> points) {
    if (points.length < 3) return double.infinity;
    var sum = 0.0;
    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += (a.longitude * b.latitude) - (b.longitude * a.latitude);
    }
    final area = sum.abs() * 0.5;
    return area > 0.0 ? area : double.infinity;
  }

  /// Resuelve el edificio o zona tocada priorizando polígonos internos (menor área
  /// y mayor prioridad de edificio frente a parqueos o áreas verdes envolventes).
  static CampusBuilding? resolveTappedBuilding(
    List<CampusBuilding> buildings,
    LatLng point,
  ) {
    final containing = <CampusBuilding>[];
    for (final b in buildings) {
      if (b.polygon.isNotEmpty &&
          DistanceCalculator.isPointInPolygon(point, b.polygon)) {
        containing.add(b);
      }
    }

    if (containing.isNotEmpty) {
      containing.sort((a, b) {
        final priorityDiff = _layerPriority(b).compareTo(_layerPriority(a));
        if (priorityDiff != 0) return priorityDiff;
        return _polygonArea(a.polygon).compareTo(_polygonArea(b.polygon));
      });
      return containing.first;
    }

    CampusBuilding? nearest;
    var nearestDist = double.infinity;
    for (final b in buildings) {
      final d = DistanceCalculator.haversineDistance(point, b.center);
      if (d <= 25.0 && d < nearestDist) {
        nearestDist = d;
        nearest = b;
      }
    }
    return nearest;
  }

  static List<Polygon> buildBuildingPolygons({
    required List<CampusBuilding> buildings,
    required CampusBuilding? selectedBuilding,
    required CampusMapLayerType activeLayer,
    required UsacMapTheme theme,
  }) {
    final ordered = List<CampusBuilding>.from(buildings)
      ..sort((a, b) {
        final aSel = selectedBuilding?.id == a.id ? 1 : 0;
        final bSel = selectedBuilding?.id == b.id ? 1 : 0;
        if (aSel != bSel) return aSel.compareTo(bSel);

        final priorityDiff = _layerPriority(a).compareTo(_layerPriority(b));
        if (priorityDiff != 0) return priorityDiff;

        return _polygonArea(b.polygon).compareTo(_polygonArea(a.polygon));
      });

    final polygons = <Polygon>[];

    for (final b in ordered) {
      final isSelected = selectedBuilding?.id == b.id;
      final colors = _getPolygonColors(b, isSelected, activeLayer, theme);
      final basePoints =
          b.polygon.isNotEmpty ? b.polygon : _generateSquare(b.center, 25.0);

      polygons.add(
        Polygon(
          points: basePoints,
          color: colors.$1,
          borderColor: colors.$2,
          borderStrokeWidth: isSelected
              ? (activeLayer.isSatelliteBased ? 2.5 : 3.0)
              : 1.5,
        ),
      );
    }

    return polygons;
  }

  static (Color, Color) _getPolygonColors(
    CampusBuilding b,
    bool isSelected,
    CampusMapLayerType activeLayer,
    UsacMapTheme theme,
  ) {
    if (activeLayer.isSatelliteBased) {
      if (isSelected) {
        return (
          theme.accentColor.withValues(alpha: 0.25),
          Colors.white,
        );
      }
      return (
        Colors.white.withValues(alpha: 0.20),
        Colors.white.withValues(alpha: 0.85),
      );
    }

    if (isSelected) {
      return (
        theme.buildingSelectedColor,
        theme.buildingSelectedBorderColor,
      );
    }
    switch (b.category.toLowerCase()) {
      case 'green_area':
      case 'garden':
      case 'park':
        return theme.isDark
            ? (const Color(0x4022C55E), const Color(0xFF4ADE80))
            : (const Color(0x354CAF50), const Color(0xFF2E7D32));
      case 'parking':
        return theme.isDark
            ? (const Color(0x4094A3B8), const Color(0xFFCBD5E1))
            : (const Color(0x30607D8B), const Color(0xFF546E7A));
      case 'sports':
        return theme.isDark
            ? (const Color(0x40FB923C), const Color(0xFFFDBA74))
            : (const Color(0x35FF9800), const Color(0xFFE65100));
      default:
        return (
          theme.buildingDefaultColor,
          theme.buildingBorderColor,
        );
    }
  }

  static List<LatLng> _generateSquare(LatLng center, double radiusMeters) {
    const latToMeters = 111320.0;
    const lngToMeters = latToMeters * 0.967;
    final dLat = radiusMeters / latToMeters;
    final dLng = radiusMeters / lngToMeters;

    return [
      LatLng(center.latitude + dLat, center.longitude - dLng),
      LatLng(center.latitude + dLat, center.longitude + dLng),
      LatLng(center.latitude - dLat, center.longitude + dLng),
      LatLng(center.latitude - dLat, center.longitude - dLng),
      LatLng(center.latitude + dLat, center.longitude - dLng),
    ];
  }

  static List<Polyline> buildRoutePolylines({
    required CampusRoute route,
    List<CampusRoute> alternativeRoutes = const [],
    required UsacMapTheme theme,
  }) {
    final polylines = <Polyline>[];
    final primarySignature = route.nodes.map((n) => n.id).join(',');

    for (final alt in alternativeRoutes) {
      if (identical(alt, route) || alt.points.length < 2) continue;
      final altSignature = alt.nodes.map((n) => n.id).join(',');
      if (altSignature == primarySignature) continue;
      polylines.add(
        Polyline(
          points: alt.points,
          strokeWidth: (theme.routeWidth - 1.0).clamp(2.5, 6.0),
          color: theme.textSecondaryColor.withValues(alpha: 0.45),
        ),
      );
    }

    if (route.edges.isEmpty) {
      polylines.add(
        Polyline(
          points: route.points,
          strokeWidth: theme.routeWidth,
          color: theme.routeStandardColor,
        ),
      );
      return polylines;
    }

    for (int i = 0; i < route.edges.length && i + 1 < route.nodes.length; i++) {
      final edge = route.edges[i];
      final start = route.nodes[i].location;
      final end = route.nodes[i + 1].location;

      Color color;
      double width = theme.routeWidth;
      if (edge.type == 'stairs') {
        color = theme.routeStairsColor;
        width += 1.5;
      } else if (edge.type == 'covered') {
        color = theme.routeCoveredColor;
      } else {
        color = theme.routeStandardColor;
      }

      polylines.add(
        Polyline(
          points: [start, end],
          strokeWidth: width,
          color: color,
        ),
      );
    }

    return polylines;
  }

  static Marker? buildUserLocationMarker({
    required UsacMapTheme theme,
    required LatLng? userLocation,
    required double? userHeading,
    required ValueChanged<LatLng>? onUserLocationTap,
  }) {
    if (userLocation == null) return null;
    return Marker(
      point: userLocation,
      width: 36.0,
      height: 36.0,
      child: GestureDetector(
        onTap: () => onUserLocationTap?.call(userLocation),
        child: Container(
          decoration: BoxDecoration(
            color: theme.userLocationColor.withValues(alpha: 0.28),
            shape: BoxShape.circle,
          ),
          padding: const EdgeInsets.all(4.0),
          child: Container(
            decoration: BoxDecoration(
              color: theme.userLocationColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.0),
            ),
            child: userHeading != null
                ? Transform.rotate(
                    angle: userHeading * pi / 180.0,
                    child: const Icon(
                      Icons.navigation,
                      color: Colors.white,
                      size: 14.0,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }

  static Marker _buildPlacePinMarker({
    required CampusPlaceItem item,
    required bool isSelected,
    required UsacMapTheme theme,
    required ValueChanged<CampusBuilding> onBuildingPinTap,
    required void Function(CampusPoi poi, CampusBuilding? parent) onPoiPinTap,
  }) {
    return Marker(
      point: item.location,
      width: 48.0,
      height: 54.0,
      alignment: Alignment.topCenter,
      child: CampusMapPin(
        icon: campusCategoryIcon(item.category),
        isSelected: isSelected,
        tooltip: stripCampusParenthetical(item.name),
        theme: theme,
        onTap: () {
          if (item.poi != null) {
            onPoiPinTap(item.poi!, item.building);
          } else if (item.building != null) {
            onBuildingPinTap(item.building!);
          }
        },
      ),
    );
  }

  static List<Marker> buildMarkers({
    required UsacMapTheme theme,
    required LatLng? userLocation,
    required double? userHeading,
    required CampusBuilding? selectedBuilding,
    required CampusPoi? selectedPoi,
    required int selectedFloor,
    required CampusRoute? currentRoute,
    required List<CampusPlaceItem> filteredPlaces,
    required bool showFilterPins,
    required ValueChanged<LatLng>? onUserLocationTap,
    required ValueChanged<CampusBuilding> onBuildingPinTap,
    required void Function(CampusPoi poi, CampusBuilding? parent) onPoiPinTap,
    double mapZoom = 17.0,
    ValueChanged<LatLng>? onClusterTap,
    bool includeUserLocation = true,
  }) {
    final markers = <Marker>[];
    final hasActiveRoute =
        currentRoute != null && currentRoute.points.isNotEmpty;

    if (includeUserLocation) {
      final userMarker = buildUserLocationMarker(
        theme: theme,
        userLocation: userLocation,
        userHeading: userHeading,
        onUserLocationTap: onUserLocationTap,
      );
      if (userMarker != null) {
        markers.add(userMarker);
      }
    }

    if (showFilterPins) {
      if (mapZoom < 16.8 && filteredPlaces.length > 1) {
        final cellSize = (0.00045 * math.pow(2.0, 16.8 - mapZoom))
            .clamp(0.00045, 0.006)
            .toDouble();
        final grid = <(int, int), List<CampusPlaceItem>>{};

        for (final item in filteredPlaces) {
          final isSelected = (selectedPoi?.id == item.id) ||
              (selectedPoi == null && selectedBuilding?.id == item.id);
          if (isSelected) {
            if (hasActiveRoute) continue;
            markers.add(
              _buildPlacePinMarker(
                item: item,
                isSelected: true,
                theme: theme,
                onBuildingPinTap: onBuildingPinTap,
                onPoiPinTap: onPoiPinTap,
              ),
            );
            continue;
          }
          final cellX = (item.location.longitude / cellSize).floor();
          final cellY = (item.location.latitude / cellSize).floor();
          grid.putIfAbsent((cellX, cellY), () => <CampusPlaceItem>[]).add(item);
        }

        for (final cluster in grid.values) {
          if (cluster.length == 1) {
            markers.add(
              _buildPlacePinMarker(
                item: cluster.first,
                isSelected: false,
                theme: theme,
                onBuildingPinTap: onBuildingPinTap,
                onPoiPinTap: onPoiPinTap,
              ),
            );
          } else {
            double sumLat = 0.0;
            double sumLng = 0.0;
            for (final item in cluster) {
              sumLat += item.location.latitude;
              sumLng += item.location.longitude;
            }
            final centroid = LatLng(
              sumLat / cluster.length,
              sumLng / cluster.length,
            );
            markers.add(
              Marker(
                point: centroid,
                width: 36.0,
                height: 36.0,
                child: Tooltip(
                  message: '${cluster.length} lugares',
                  child: GestureDetector(
                    onTap: () => onClusterTap?.call(centroid),
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.primaryColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: theme.surfaceColor,
                          width: 2.0,
                        ),
                        boxShadow: theme.floatingShadow,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${cluster.length}',
                        style: TextStyle(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w700,
                          color: theme.onPrimaryColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
        }
      } else {
        for (final item in filteredPlaces) {
          final isSelected = (selectedPoi?.id == item.id) ||
              (selectedPoi == null && selectedBuilding?.id == item.id);
          if (hasActiveRoute && isSelected) continue;
          markers.add(
            _buildPlacePinMarker(
              item: item,
              isSelected: isSelected,
              theme: theme,
              onBuildingPinTap: onBuildingPinTap,
              onPoiPinTap: onPoiPinTap,
            ),
          );
        }
      }
    }

    if (selectedBuilding != null && !hasActiveRoute) {
      final primaryPinLocation = selectedPoi?.location ?? selectedBuilding.center;

      if (!showFilterPins) {
        if (selectedPoi != null) {
          markers.add(
            Marker(
              point: primaryPinLocation,
              width: 48.0,
              height: 54.0,
              alignment: Alignment.topCenter,
              child: CampusMapPin(
                icon: campusCategoryIcon(selectedPoi.category),
                isSelected: true,
                tooltip: stripCampusParenthetical(selectedPoi.name),
                theme: theme,
                onTap: () => onPoiPinTap(selectedPoi, selectedBuilding),
              ),
            ),
          );
        } else {
          markers.add(
            Marker(
              point: selectedBuilding.center,
              width: 48.0,
              height: 54.0,
              alignment: Alignment.topCenter,
              child: CampusMapPin(
                icon: campusCategoryIcon(selectedBuilding.category),
                isSelected: true,
                tooltip: stripCampusParenthetical(selectedBuilding.name),
                theme: theme,
                onTap: () => onBuildingPinTap(selectedBuilding),
              ),
            ),
          );
        }
      }

      for (final entrance in selectedBuilding.entrances) {
        if (DistanceCalculator.haversineDistance(
              entrance.location,
              primaryPinLocation,
            ) <
            10.0) {
          continue;
        }
        markers.add(
          Marker(
            point: entrance.location,
            width: 16.0,
            height: 16.0,
            child: Tooltip(
              message: stripCampusParenthetical(entrance.name),
              child: Center(
                child: Container(
                  width: 12.0,
                  height: 12.0,
                  decoration: BoxDecoration(
                    color: theme.selectedPinColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.0),
                    boxShadow: theme.floatingShadow,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    if (hasActiveRoute) {
      final originPt = currentRoute.points.first;
      final destPt = currentRoute.points.last;
      final destCategory =
          selectedPoi?.category ?? selectedBuilding?.category ?? '';
      final destLabel = stripCampusParenthetical(
        selectedPoi?.name ?? selectedBuilding?.name ?? 'Destino',
      );

      markers.add(
        Marker(
          point: originPt,
          width: 16.0,
          height: 16.0,
          child: Center(
            child: Container(
              width: 14.0,
              height: 14.0,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.routeStandardColor,
                  width: 3.5,
                ),
                boxShadow: theme.floatingShadow,
              ),
            ),
          ),
        ),
      );

      markers.add(
        Marker(
          point: destPt,
          width: 48.0,
          height: 54.0,
          alignment: Alignment.topCenter,
          child: CampusMapPin(
            icon: campusCategoryIcon(destCategory),
            isSelected: true,
            tooltip: destLabel,
            theme: theme,
            onTap: () {
              if (selectedPoi != null) {
                onPoiPinTap(selectedPoi, selectedBuilding);
              } else if (selectedBuilding != null) {
                onBuildingPinTap(selectedBuilding);
              }
            },
          ),
        ),
      );
    }

    return markers;
  }

  static List<Marker> buildIncidentMarkers({
    required List<CampusIncident> incidents,
    required UsacMapTheme theme,
    required ValueChanged<CampusIncident> onIncidentTap,
  }) {
    final markers = <Marker>[];
    for (final inc in incidents) {
      final (color, icon) = switch (inc.type) {
        CampusIncidentType.closure => (Colors.red.shade700, Icons.block_rounded),
        CampusIncidentType.parkingFull => (
            Colors.deepOrange.shade700,
            Icons.local_parking_rounded
          ),
        CampusIncidentType.gateCongestion => (
            Colors.amber.shade800,
            Icons.traffic_rounded
          ),
        CampusIncidentType.rainHazard => (
            Colors.blue.shade700,
            Icons.water_drop_rounded
          ),
        CampusIncidentType.construction => (
            Colors.orange.shade800,
            Icons.construction_rounded
          ),
        CampusIncidentType.other => (
            theme.primaryColor,
            Icons.warning_amber_rounded
          ),
      };

      markers.add(
        Marker(
          point: inc.location,
          width: 36.0,
          height: 36.0,
          child: Tooltip(
            message: stripCampusParenthetical(inc.title),
            child: GestureDetector(
              onTap: () => onIncidentTap(inc),
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.0),
                  boxShadow: theme.floatingShadow,
                ),
                child: Icon(icon, color: Colors.white, size: 18.0),
              ),
            ),
          ),
        ),
      );
    }
    return markers;
  }
}
