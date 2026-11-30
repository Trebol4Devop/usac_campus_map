import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../../models/campus_building.dart';
import '../../models/campus_poi.dart';
import '../../models/campus_review.dart';
import '../themes/usac_map_theme.dart';
import 'campus_map_pin.dart';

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
    final tintColor = _categoryTintColor(item.category);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 165.0,
        height: 150.0,
        decoration: BoxDecoration(
          color: theme.surfaceColor,
          borderRadius: BorderRadius.circular(16.0),
          border: Border.all(
            color: isSelected
                ? theme.selectedPinColor
                : theme.textPrimaryColor.withValues(alpha: 0.08),
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: theme.cardShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabecera visual compacta según categoría
            Container(
              height: 52.0,
              padding: const EdgeInsets.symmetric(
                horizontal: 10.0,
                vertical: 8.0,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    tintColor.withValues(alpha: 0.16),
                    tintColor.withValues(alpha: 0.06),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 32.0,
                    height: 32.0,
                    decoration: BoxDecoration(
                      color: theme.surfaceColor,
                      borderRadius: BorderRadius.circular(10.0),
                      boxShadow: theme.cardShadow,
                    ),
                    child: Icon(
                      campusCategoryIcon(item.category),
                      color: isSelected ? theme.selectedPinColor : tintColor,
                      size: 18.0,
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (item.code.isNotEmpty)
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6.0,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: theme.surfaceColor,
                                borderRadius: BorderRadius.circular(7.0),
                              ),
                              child: Text(
                                item.code,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: theme.primaryColor,
                                ),
                              ),
                            ),
                          ),
                        if (totalReviews > 0) ...[
                          const SizedBox(width: 4.0),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5.0,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: theme.surfaceColor,
                              borderRadius: BorderRadius.circular(7.0),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  size: 11.5,
                                  color: Colors.amber.shade700,
                                ),
                                const SizedBox(width: 2.0),
                                Text(
                                  avgRating.toStringAsFixed(1),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: theme.textPrimaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Contenido de la tarjeta
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10.0, 8.0, 10.0, 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.cardTitleTextStyle.copyWith(
                        fontSize: 13.0,
                        height: 1.2,
                      ),
                    ),
                    Row(
                      children: [
                        Icon(
                          item.distanceMeters != null
                              ? Icons.directions_walk_rounded
                              : Icons.location_on_outlined,
                          size: 12.0,
                          color: theme.textSecondaryColor,
                        ),
                        const SizedBox(width: 4.0),
                        Expanded(
                          child: Text(
                            _buildSubtitle(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.subtitleTextStyle.copyWith(
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _categoryTintColor(String category) {
    switch (category.toLowerCase()) {
      case 'faculty':
        return theme.primaryColor;
      case 'library':
      case 'bibliotecas':
        return const Color(0xFF0F766E);
      case 'cafeterias':
        return const Color(0xFFD97706);
      case 'parking':
        return const Color(0xFF475569);
      case 'sports':
        return const Color(0xFFEA580C);
      case 'green_area':
      case 'garden':
      case 'park':
        return const Color(0xFF15803D);
      default:
        return theme.selectedPinColor;
    }
  }

  String _buildSubtitle() {
    if (item.distanceMeters != null) {
      final meters = item.distanceMeters!.round();
      final mins = (meters / 75.0).ceil().clamp(1, 99);
      return '$meters m • ~$mins min';
    }
    if (item.poi != null && item.building != null) {
      return '${item.building!.name} • Nivel ${item.poi!.floorLevel}';
    }
    if (item.building != null && item.building!.floorsCount > 1) {
      return '${item.building!.floorsCount} niveles';
    }
    return item.category.toUpperCase();
  }
}
