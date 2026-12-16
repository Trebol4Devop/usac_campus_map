import 'package:flutter/material.dart' hide NavigationMode;

import '../../../controllers/usac_campus_map_controller.dart';
import '../../../engine/search_engine.dart';
import '../../../models/campus_route.dart';
import '../../../models/navigation_mode.dart';
import '../../themes/campus_ui_icons.dart';
import '../../themes/usac_map_theme.dart';
import '../campus_category_bar.dart';
import '../campus_place_card.dart';
import '../poi_detail_sheet.dart';
import 'campus_explore_sheet.dart';
import 'campus_map_controls.dart';
import 'campus_responsive.dart';

/// Barra lateral colapsada de altura completa estilo DeepSeek para PC y tableta.
class CampusCollapsedSideRail extends StatelessWidget {
  final UsacMapTheme theme;
  final bool isSettingsOpen;
  final VoidCallback onExpand;
  final VoidCallback onSearchTap;
  final VoidCallback onOpenSettingsTap;
  final VoidCallback? onToggleDarkMode;

  const CampusCollapsedSideRail({
    super.key,
    required this.theme,
    required this.isSettingsOpen,
    required this.onExpand,
    required this.onSearchTap,
    required this.onOpenSettingsTap,
    this.onToggleDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    final radius = theme.controlBorderRadius;
    return SizedBox(
      width: 52.0,
      height: double.infinity,
      child: Material(
        color: theme.surfaceColor,
        shape: Border(
          right: BorderSide(color: theme.borderColor),
        ),
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 10.0),
              _RailIconButton(
                icon: CampusUiIcons.sidebar,
                tooltip: 'Expandir panel',
                radius: radius,
                theme: theme,
                onTap: onExpand,
              ),
              const SizedBox(height: 6.0),
              _RailIconButton(
                icon: CampusUiIcons.search,
                tooltip: 'Buscar',
                radius: radius,
                theme: theme,
                onTap: onSearchTap,
              ),
              const Spacer(),
              if (onToggleDarkMode != null) ...[
                _RailIconButton(
                  icon: theme.isDark ? CampusUiIcons.sun : CampusUiIcons.moon,
                  radius: radius,
                  theme: theme,
                  onTap: onToggleDarkMode!,
                ),
                const SizedBox(height: 6.0),
              ],
              _RailIconButton(
                icon: CampusUiIcons.settings,
                tooltip: 'Configuración',
                radius: radius,
                theme: theme,
                isActive: isSettingsOpen,
                onTap: onOpenSettingsTap,
              ),
              const SizedBox(height: 12.0),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailIconButton extends StatelessWidget {
  final IconData icon;
  final String? tooltip;
  final double radius;
  final UsacMapTheme theme;
  final bool isActive;
  final VoidCallback onTap;

  const _RailIconButton({
    required this.icon,
    this.tooltip,
    required this.radius,
    required this.theme,
    this.isActive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: isActive ? theme.surfaceMutedColor : Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: 36.0,
          height: 36.0,
          child: Icon(
            icon,
            size: 19.0,
            color: isActive ? theme.textPrimaryColor : theme.textSecondaryColor,
          ),
        ),
      ),
    );
    if (tooltip == null || tooltip!.isEmpty) {
      return button;
    }
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Panel lateral fijo para escritorio y tableta con encabezado limpio y botón
/// integrado de contracción estilo barra lateral moderna.
class CampusSidePanel extends StatelessWidget {
  final double width;
  final UsacCampusMapController controller;
  final UsacMapTheme theme;
  final String headerTitle;
  final List<CampusPlaceItem> filteredPlaces;
  final CampusCategoryItem? activeCategory;
  final bool showParkingAndAccessLayer;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final List<SearchResult> searchResults;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<SearchResult> onResultSelected;
  final ValueChanged<CampusCategoryItem?> onCategorySelected;
  final ValueChanged<CampusPlaceItem> onPlaceTapped;
  final VoidCallback onClearSelectionAndFilters;
  final void Function(NavigationMode mode) onNavigate;
  final void Function(NavigationMode mode) onNavigateWithCustomOrigin;
  final ValueChanged<NavigationMode> onModeSelected;
  final VoidCallback onStopNavigation;
  final VoidCallback onRecenterRoute;
  final VoidCallback? onCollapse;
  final VoidCallback? onToggleDarkMode;
  final bool isSettingsOpen;
  final VoidCallback? onOpenSettingsTap;
  final Widget? detailFooter;
  final CampusPlaceCardBuilder? placeCardBuilder;

  const CampusSidePanel({
    super.key,
    required this.width,
    required this.controller,
    required this.theme,
    required this.headerTitle,
    required this.filteredPlaces,
    required this.activeCategory,
    required this.showParkingAndAccessLayer,
    required this.searchController,
    required this.searchFocusNode,
    required this.searchResults,
    required this.onQueryChanged,
    required this.onClearSearch,
    required this.onResultSelected,
    required this.onCategorySelected,
    required this.onPlaceTapped,
    required this.onClearSelectionAndFilters,
    required this.onNavigate,
    required this.onNavigateWithCustomOrigin,
    required this.onModeSelected,
    required this.onStopNavigation,
    required this.onRecenterRoute,
    this.onCollapse,
    this.onToggleDarkMode,
    this.isSettingsOpen = false,
    this.onOpenSettingsTap,
    this.detailFooter,
    this.placeCardBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final radius = theme.controlBorderRadius;
    final hasQuery = searchController.text.trim().isNotEmpty;
    final currentRoute = controller.currentRoute;
    final selectedBuilding = controller.selectedBuilding;
    final selectedPoi = controller.selectedPoi;
    final hasSelectionOrFilter = activeCategory != null ||
        showParkingAndAccessLayer ||
        selectedBuilding != null ||
        selectedPoi != null;

    return SizedBox(
      width: width,
      child: Material(
        color: theme.surfaceColor,
        shape: Border(
          right: BorderSide(color: theme.borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 48.0,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Campus USAC',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleTextStyle.copyWith(fontSize: 14.5),
                      ),
                    ),
                    if (onToggleDarkMode != null)
                      Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(radius),
                        child: InkWell(
                          onTap: onToggleDarkMode,
                          borderRadius: BorderRadius.circular(radius),
                          child: SizedBox(
                            width: 32.0,
                            height: 32.0,
                            child: Icon(
                              theme.isDark
                                  ? CampusUiIcons.sun
                                  : CampusUiIcons.moon,
                              size: 18.0,
                              color: theme.textSecondaryColor,
                            ),
                          ),
                        ),
                      ),
                    if (onOpenSettingsTap != null) ...[
                      if (onToggleDarkMode != null) const SizedBox(width: 2.0),
                      Tooltip(
                        message: 'Configuración',
                        child: Material(
                          color: isSettingsOpen
                              ? theme.surfaceMutedColor
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(radius),
                          child: InkWell(
                            onTap: onOpenSettingsTap,
                            borderRadius: BorderRadius.circular(radius),
                            child: SizedBox(
                              width: 32.0,
                              height: 32.0,
                              child: Icon(
                                CampusUiIcons.settings,
                                size: 18.0,
                                color: isSettingsOpen
                                    ? theme.textPrimaryColor
                                    : theme.textSecondaryColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (onCollapse != null) ...[
                      if (onToggleDarkMode != null || onOpenSettingsTap != null)
                        const SizedBox(width: 2.0),
                      Tooltip(
                        message: 'Contraer panel',
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(radius),
                          child: InkWell(
                            onTap: onCollapse,
                            borderRadius: BorderRadius.circular(radius),
                            child: SizedBox(
                              width: 32.0,
                              height: 32.0,
                              child: Icon(
                                CampusUiIcons.sidebar,
                                size: 18.0,
                                color: theme.textSecondaryColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 10.0),
              child: Container(
                height: 38.0,
                decoration: BoxDecoration(
                  color: theme.surfaceMutedColor,
                  borderRadius: BorderRadius.circular(radius),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 10.0),
                    Icon(
                      CampusUiIcons.search,
                      size: 16.0,
                      color: theme.textSecondaryColor,
                    ),
                    const SizedBox(width: 8.0),
                    Expanded(
                      child: TextField(
                        controller: searchController,
                        focusNode: searchFocusNode,
                        textInputAction: TextInputAction.search,
                        style: TextStyle(
                          fontSize: 13.0,
                          color: theme.textPrimaryColor,
                        ),
                        onChanged: onQueryChanged,
                        decoration: InputDecoration(
                          hintText: 'Buscar...',
                          hintStyle:
                              theme.subtitleTextStyle.copyWith(fontSize: 13.0),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (hasQuery)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Limpiar',
                        icon: Icon(
                          CampusUiIcons.close,
                          size: 15.0,
                          color: theme.textSecondaryColor,
                        ),
                        onPressed: onClearSearch,
                      ),
                  ],
                ),
              ),
            ),
            Divider(
              height: 1.0,
              color: theme.borderColor.withValues(alpha: 0.6),
            ),
            Expanded(
              child: hasQuery
                  ? _buildSearchResultsList()
                  : (currentRoute != null
                      ? _buildActiveRouteBody(currentRoute)
                      : ((selectedBuilding != null || selectedPoi != null)
                          ? _buildInspectorBody(
                              selectedBuilding: selectedBuilding,
                              selectedPoi: selectedPoi,
                            )
                          : _buildExploreBody(
                              hasSelectionOrFilter: hasSelectionOrFilter,
                            ))),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResultsList() {
    if (searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            'Sin resultados',
            textAlign: TextAlign.center,
            style: theme.subtitleTextStyle,
          ),
        ),
      );
    }

    final radius = theme.controlBorderRadius;
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 6.0),
      itemCount: searchResults.length,
      separatorBuilder: (_, __) => const SizedBox(height: 2.0),
      itemBuilder: (_, index) {
        final r = searchResults[index];
        final subtitle = stripCampusParenthetical(r.subtitle);
        return ListTile(
          dense: true,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
          leading: Icon(
            CampusUiIcons.categoryIcon(r.category),
            size: 18.0,
            color: theme.textSecondaryColor,
          ),
          title: Text(
            stripCampusParenthetical(r.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.cardTitleTextStyle,
          ),
          subtitle: subtitle.isEmpty
              ? null
              : Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.subtitleTextStyle,
                ),
          onTap: () => onResultSelected(r),
        );
      },
    );
  }

  Widget _buildActiveRouteBody(CampusRoute route) {
    final tracking = controller.navigationTrackingState;
    final remainingMeters = tracking?.remainingDistance ?? route.totalDistance;
    final remainingMinutes = tracking != null
        ? (tracking.remainingDurationSeconds / 60.0).ceil()
        : route.estimatedTimeMinutes.ceil();
    final destinationName = stripCampusParenthetical(
      controller.selectedPoi?.name ??
          controller.selectedBuilding?.name ??
          'Destino',
    );
    final alternatives = controller.alternativeRoutes;
    final radius = theme.controlBorderRadius;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 12.0, 12.0, 10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$remainingMinutes min · ${remainingMeters.round()} m',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: theme.primaryColor,
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        Text(
                          destinationName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.subtitleTextStyle,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Centrar',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      CampusUiIcons.location,
                      size: 18.0,
                      color: theme.textPrimaryColor,
                    ),
                    onPressed: onRecenterRoute,
                  ),
                  const SizedBox(width: 4.0),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red.shade600,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8.0,
                        vertical: 6.0,
                      ),
                    ),
                    onPressed: onStopNavigation,
                    icon: const Icon(CampusUiIcons.close, size: 14.0),
                    label: const Text(
                      'Finalizar',
                      style: TextStyle(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10.0),
              CampusNavigationModeSelector(
                activeMode: controller.navigationMode,
                theme: theme,
                onModeSelected: onModeSelected,
                hasCoveredPaths: controller.hasCoveredPaths,
              ),
              if (alternatives.length > 1) ...[
                const SizedBox(height: 10.0),
                Wrap(
                  spacing: 6.0,
                  runSpacing: 6.0,
                  children: alternatives.map((alt) {
                    final isSelected =
                        identical(controller.currentRoute, alt) ||
                            controller.currentRoute?.mode == alt.mode;
                    final label = switch (alt.mode) {
                      NavigationMode.pedestrian => 'Peatonal',
                      NavigationMode.accessible => 'Accesible',
                      NavigationMode.covered => 'Techada',
                      NavigationMode.vehicle => 'Vehicular',
                    };
                    final mins = alt.estimatedTimeMinutes.ceil();
                    return InkWell(
                      onTap: () => controller.selectAlternativeRoute(alt),
                      borderRadius: BorderRadius.circular(radius),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9.0,
                          vertical: 6.0,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? theme.primaryColor
                              : theme.surfaceMutedColor,
                          borderRadius: BorderRadius.circular(radius),
                        ),
                        child: Text(
                          '$label · $mins min · ${alt.totalDistance.round()} m',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? theme.onPrimaryColor
                                : theme.textPrimaryColor,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
        Divider(height: 1.0, color: theme.borderColor.withValues(alpha: 0.6)),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 6.0),
            itemCount: route.steps.length,
            separatorBuilder: (_, __) => const SizedBox(height: 2.0),
            itemBuilder: (_, index) {
              final step = route.steps[index];
              final isCurrent = tracking?.currentStepIndex == index;
              final stepIcon = switch (step.type) {
                'stairs' => CampusUiIcons.stairs,
                'covered' => CampusUiIcons.covered,
                'roadway' => CampusUiIcons.vehicle,
                'arrive' => CampusUiIcons.arrive,
                _ => CampusUiIcons.walk,
              };
              return ListTile(
                dense: true,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius),
                ),
                selected: isCurrent,
                selectedTileColor:
                    theme.primaryColor.withValues(alpha: 0.08),
                leading: Icon(
                  stepIcon,
                  size: 17.0,
                  color: isCurrent
                      ? theme.primaryColor
                      : theme.textSecondaryColor,
                ),
                title: Text(
                  stripCampusParenthetical(step.instruction),
                  style: theme.cardTitleTextStyle,
                ),
                subtitle: Text(
                  step.distance > 0
                      ? '${step.distance.toStringAsFixed(0)} m'
                      : 'Llegada',
                  style: theme.subtitleTextStyle,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInspectorBody({
    required dynamic selectedBuilding,
    required dynamic selectedPoi,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 0.0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              button: true,
              label: 'Volver',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClearSelectionAndFilters,
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Icon(
                      CampusUiIcons.caretLeft,
                      size: 18.0,
                      color: theme.textPrimaryColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: PoiDetailSheet(
            embedded: true,
            building: controller.selectedBuilding,
            poi: controller.selectedPoi,
            currentFloor: controller.selectedFloor,
            userLocation: controller.userLocation,
            theme: theme,
            communityRepository: controller.communityRepository,
            footer: detailFooter,
            hasCoveredPaths: controller.hasCoveredPaths,
            onFloorSelected: controller.selectFloor,
            onNavigate: onNavigate,
            onNavigateWithCustomOrigin: onNavigateWithCustomOrigin,
          ),
        ),
      ],
    );
  }

  Widget _buildExploreBody({required bool hasSelectionOrFilter}) {
    final radius = theme.controlBorderRadius;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 10.0, 12.0, 8.0),
          child: Wrap(
            spacing: 6.0,
            runSpacing: 6.0,
            children: kDefaultCampusCategories.map((cat) {
              final active = activeCategory?.id == cat.id;
              return Material(
                color: active ? theme.chipActiveColor : theme.chipInactiveColor,
                borderRadius: BorderRadius.circular(radius),
                child: InkWell(
                  onTap: () => onCategorySelected(active ? null : cat),
                  borderRadius: BorderRadius.circular(radius),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10.0,
                      vertical: 6.0,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          cat.icon,
                          size: 14.0,
                          color: active
                              ? theme.onChipActiveColor
                              : theme.textPrimaryColor,
                        ),
                        const SizedBox(width: 5.0),
                        Text(
                          cat.label,
                          style: TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w600,
                            color: active
                                ? theme.onChipActiveColor
                                : theme.textPrimaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 6.0, 12.0, 4.0),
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
                        style: theme.titleTextStyle.copyWith(fontSize: 13.5),
                      ),
                    ),
                    const SizedBox(width: 6.0),
                    Text(
                      '${filteredPlaces.length}',
                      style: theme.subtitleTextStyle.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasSelectionOrFilter)
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: theme.primaryColor,
                  ),
                  onPressed: onClearSelectionAndFilters,
                  child: const Text(
                    'Limpiar',
                    style:
                        TextStyle(fontSize: 12.0, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: filteredPlaces.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(
                      'Sin lugares',
                      textAlign: TextAlign.center,
                      style: theme.subtitleTextStyle,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6.0,
                    vertical: 4.0,
                  ),
                  itemCount: filteredPlaces.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 2.0),
                  itemBuilder: (context, index) {
                    final item = filteredPlaces[index];
                    if (placeCardBuilder != null) {
                      return Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: placeCardBuilder!(
                          context,
                          item,
                          false,
                          () => onPlaceTapped(item),
                        ),
                      );
                    }
                    final avgRating = item.rating?.averageRating ?? 0.0;
                    final totalReviews = item.rating?.totalReviews ?? 0;
                    final subtitle = _subtitleFor(item, avgRating, totalReviews);
                    return ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(radius),
                      ),
                      leading: Icon(
                        CampusUiIcons.categoryIcon(item.category),
                        size: 18.0,
                        color: theme.textSecondaryColor,
                      ),
                      title: Text(
                        stripCampusParenthetical(item.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.cardTitleTextStyle,
                      ),
                      subtitle: subtitle.isEmpty
                          ? null
                          : Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.subtitleTextStyle,
                            ),
                      onTap: () => onPlaceTapped(item),
                    );
                  },
                ),
        ),
      ],
    );
  }

  String _subtitleFor(
    CampusPlaceItem item,
    double avgRating,
    int totalReviews,
  ) {
    final parts = <String>[];
    if (item.code.isNotEmpty) parts.add(item.code);
    if (item.distanceMeters != null) {
      parts.add('${item.distanceMeters!.round()} m');
    } else if (item.building != null && item.building!.floorsCount > 1) {
      parts.add('${item.building!.floorsCount} niveles');
    }
    if (totalReviews > 0) {
      parts.add('${avgRating.toStringAsFixed(1)}★');
    }
    return parts.join(' · ');
  }
}
