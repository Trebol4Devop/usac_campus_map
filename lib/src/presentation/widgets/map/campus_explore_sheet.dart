import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../themes/campus_ui_icons.dart';
import '../../themes/usac_map_theme.dart';
import '../campus_category_bar.dart';
import '../campus_place_card.dart';
import 'campus_responsive.dart';

/// Builder opcional para personalizar las tarjetas del carrusel inferior.
typedef CampusPlaceCardBuilder = Widget Function(
  BuildContext context,
  CampusPlaceItem item,
  bool isSelected,
  VoidCallback onTap,
);

/// Panel inferior acoplado de exploración del campus (teléfonos) con carrusel
/// de lugares y barra de chips por categoría.
class CampusExploreSheet extends StatelessWidget {
  final Key? panelKey;
  final String headerTitle;
  final List<CampusPlaceItem> places;
  final String? selectedBuildingId;
  final String? selectedPoiId;
  final CampusCategoryItem? selectedCategory;
  final UsacMapTheme theme;
  final ValueChanged<CampusCategoryItem?> onCategorySelected;
  final ValueChanged<CampusPlaceItem> onPlaceTapped;
  final VoidCallback onShowAllPressed;
  final CampusPlaceCardBuilder? placeCardBuilder;

  const CampusExploreSheet({
    super.key,
    this.panelKey,
    required this.headerTitle,
    required this.places,
    this.selectedBuildingId,
    this.selectedPoiId,
    required this.selectedCategory,
    required this.theme,
    required this.onCategorySelected,
    required this.onPlaceTapped,
    required this.onShowAllPressed,
    this.placeCardBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: panelKey,
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(theme.sheetBorderRadius),
        ),
        border: Border(
          top: BorderSide(color: theme.borderColor),
        ),
        boxShadow: theme.floatingShadow,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36.0,
                height: 3.0,
                margin: const EdgeInsets.only(top: 8.0, bottom: 6.0),
                decoration: BoxDecoration(
                  color: theme.borderColor,
                  borderRadius: BorderRadius.circular(2.0),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14.0),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            headerTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.titleTextStyle,
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        Text(
                          '${places.length}',
                          style: theme.subtitleTextStyle.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44.0, 34.0),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                    ),
                    onPressed: places.isEmpty ? null : onShowAllPressed,
                    child: Text(
                      'Todos',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: theme.selectedPinColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6.0),
            if (places.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 14.0,
                ),
                child: Text(
                  'Sin lugares',
                  style: theme.subtitleTextStyle,
                ),
              )
            else
              SizedBox(
                height: 142.0,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14.0),
                  itemCount: places.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10.0),
                  itemBuilder: (context, index) {
                    final item = places[index];
                    final isSelected = (selectedPoiId == item.id) ||
                        (selectedPoiId == null &&
                            selectedBuildingId == item.id);
                    void handleTap() => onPlaceTapped(item);
                    if (placeCardBuilder != null) {
                      return placeCardBuilder!(
                        context,
                        item,
                        isSelected,
                        handleTap,
                      );
                    }
                    return CampusPlaceCard(
                      item: item,
                      isSelected: isSelected,
                      theme: theme,
                      onTap: handleTap,
                    );
                  },
                ),
              ),
            const SizedBox(height: 8.0),
            CampusCategoryBar(
              selectedCategory: selectedCategory,
              theme: theme,
              onCategorySelected: onCategorySelected,
            ),
          ],
        ),
      ),
    );
  }
}

/// Despliega la lista completa de lugares filtrados de forma adaptativa.
Future<void> showAllCampusPlacesModal({
  required BuildContext context,
  required String title,
  required List<CampusPlaceItem> items,
  required UsacMapTheme theme,
  required ValueChanged<CampusPlaceItem> onPlaceSelected,
}) {
  final isWide = MediaQuery.sizeOf(context).width >= 640.0;
  final radius = theme.controlBorderRadius;

  return showCampusAdaptivePanel<void>(
    context: context,
    theme: theme,
    dialogMaxWidth: 480.0,
    dialogMaxHeight: 580.0,
    builder: (ctx) {
      final height = math.min(MediaQuery.of(ctx).size.height * 0.72, 560.0);
      return SafeArea(
        top: false,
        child: SizedBox(
          height: height,
          child: Column(
            children: [
              if (!isWide)
                Center(
                  child: Container(
                    width: 36.0,
                    height: 3.0,
                    margin: const EdgeInsets.only(top: 10.0, bottom: 8.0),
                    decoration: BoxDecoration(
                      color: theme.borderColor,
                      borderRadius: BorderRadius.circular(2.0),
                    ),
                  ),
                )
              else
                const SizedBox(height: 12.0),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '$title · ${items.length}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleTextStyle,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar',
                      icon: Icon(
                        CampusUiIcons.close,
                        size: 18.0,
                        color: theme.textPrimaryColor,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1.0, color: theme.borderColor),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6.0,
                    vertical: 4.0,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 2.0),
                  itemBuilder: (_, index) {
                    final item = items[index];
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(radius),
                      ),
                      leading: Icon(
                        CampusUiIcons.categoryIcon(item.category),
                        color: theme.textSecondaryColor,
                        size: 18.0,
                      ),
                      title: Text(
                        stripCampusParenthetical(item.name),
                        style: theme.cardTitleTextStyle,
                      ),
                      subtitle: item.distanceMeters != null
                          ? Text(
                              '${item.distanceMeters!.round()} m',
                              style: theme.subtitleTextStyle,
                            )
                          : null,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        onPlaceSelected(item);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
