import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../models/campus_building.dart';
import '../../models/campus_poi.dart';
import '../../models/campus_review.dart';
import '../themes/campus_ui_icons.dart';
import '../themes/usac_map_theme.dart';
import 'map/campus_responsive.dart';

/// Elemento unificado (edificio o POI) mostrado en el carrusel y lista de exploración.
class CampusPlaceItem {
  final String id;
  final String name;
  final String code;
  final String category;
  final LatLng location;
  final CampusBuilding? building;
  final CampusPoi? poi;
  final double? distanceMeters;
  final CampusRatingAggregate? rating;

  const CampusPlaceItem({
    required this.id,
    required this.name,
    required this.code,
    required this.category,
    required this.location,
    this.building,
    this.poi,
    this.distanceMeters,
    this.rating,
  });

  bool get isBuilding => poi == null && building != null;
}

/// Tarjeta visual para el carrusel horizontal del panel inferior.
class CampusPlaceCard extends StatelessWidget {
  final CampusPlaceItem item;
  final bool isSelected;
  final VoidCallback onTap;
  final UsacMapTheme theme;

  const CampusPlaceCard({
    super.key,
    required this.item,
    this.isSelected = false,
    required this.onTap,
    this.theme = const UsacMapTheme(),
  });

  @override
  Widget build(BuildContext context) {
    final avgRating = item.rating?.averageRating ?? 0.0;
    final totalReviews = item.rating?.totalReviews ?? 0;
    final subtitle = _buildSubtitle();
    final radius = theme.controlBorderRadius;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 172.0,
        height: 96.0,
        padding: const EdgeInsets.all(11.0),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.primaryColor.withValues(alpha: 0.10)
              : theme.surfaceMutedColor,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1.0),
                  child: Icon(
                    CampusUiIcons.categoryIcon(item.category),
                    color:
                        isSelected ? theme.primaryColor : theme.textSecondaryColor,
                    size: 16.0,
                  ),
                ),
                const SizedBox(width: 7.0),
                Expanded(
                  child: Text(
                    stripCampusParenthetical(item.name),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.cardTitleTextStyle.copyWith(
                      fontSize: 12.5,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            if (subtitle.isNotEmpty || totalReviews > 0)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.subtitleTextStyle.copyWith(fontSize: 11.0),
                    ),
                  ),
                  if (totalReviews > 0) ...[
                    const SizedBox(width: 6.0),
                    Icon(
                      CampusUiIcons.starFilled,
                      size: 11.0,
                      color: Colors.amber.shade700,
                    ),
                    const SizedBox(width: 2.0),
                    Text(
                      avgRating.toStringAsFixed(1),
                      style: TextStyle(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w700,
                        color: theme.textPrimaryColor,
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _buildSubtitle() {
    if (item.distanceMeters != null) {
      final meters = item.distanceMeters!.round();
      final mins = (meters / 75.0).ceil().clamp(1, 99);
      return '$meters m · $mins min';
    }
    if (item.poi != null && item.building != null) {
      return stripCampusParenthetical(item.building!.name);
    }
    if (item.building != null && item.building!.floorsCount > 1) {
      return '${item.building!.floorsCount} niveles';
    }
    return '';
  }
}
