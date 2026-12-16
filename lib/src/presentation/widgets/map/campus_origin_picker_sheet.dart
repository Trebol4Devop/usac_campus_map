import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' hide DistanceCalculator;

import '../../../core/utils/distance_calculator.dart';
import '../../../models/campus_building.dart';
import '../../themes/campus_ui_icons.dart';
import '../../themes/usac_map_theme.dart';
import 'campus_responsive.dart';

/// Origen seleccionado por el usuario para calcular una ruta dentro del campus.
@immutable
class CampusRouteOrigin {
  final LatLng location;
  final CampusBuilding? building;
  final String label;

  const CampusRouteOrigin({
    required this.location,
    this.building,
    required this.label,
  });
}

/// Selector adaptativo de punto de partida (diálogo en PC/tableta y hoja en
/// móvil) cuando no hay GPS disponible o se desea cambiar el origen.
class CampusOriginPickerSheet {
  const CampusOriginPickerSheet._();

  static Future<CampusRouteOrigin?> show({
    required BuildContext context,
    required List<CampusBuilding> buildings,
    required UsacMapTheme theme,
    String? excludeBuildingId,
    LatLng? currentMapCenter,
    LatLng campusCenter = const LatLng(14.5868, -90.5518),
    String? destinationName,
    bool hasGpsLocation = false,
    LatLng? userLocation,
  }) {
    return showCampusAdaptivePanel<CampusRouteOrigin>(
      context: context,
      theme: theme,
      dialogMaxWidth: 460.0,
      dialogMaxHeight: 580.0,
      builder: (ctx) => _CampusOriginPickerBody(
        buildings: buildings,
        theme: theme,
        excludeBuildingId: excludeBuildingId,
        currentMapCenter: currentMapCenter,
        campusCenter: campusCenter,
        destinationName: destinationName,
        hasGpsLocation: hasGpsLocation,
        userLocation: userLocation,
      ),
    );
  }
}

class _CampusOriginPickerBody extends StatefulWidget {
  final List<CampusBuilding> buildings;
  final UsacMapTheme theme;
  final String? excludeBuildingId;
  final LatLng? currentMapCenter;
  final LatLng campusCenter;
  final String? destinationName;
  final bool hasGpsLocation;
  final LatLng? userLocation;

  const _CampusOriginPickerBody({
    required this.buildings,
    required this.theme,
    required this.excludeBuildingId,
    required this.currentMapCenter,
    required this.campusCenter,
    required this.destinationName,
    required this.hasGpsLocation,
    required this.userLocation,
  });

  @override
  State<_CampusOriginPickerBody> createState() =>
      _CampusOriginPickerBodyState();
}

class _CampusOriginPickerBodyState extends State<_CampusOriginPickerBody> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final radius = theme.controlBorderRadius;
    final media = MediaQuery.of(context);
    final isWide = media.size.width >= 640.0;
    final availableHeight = math.max(
      260.0,
      math.min((media.size.height - media.viewInsets.bottom) * 0.78, 560.0),
    );

    final q = _query.trim().toLowerCase();
    final filteredBuildings = widget.buildings.where((b) {
      if (b.id == widget.excludeBuildingId) return false;
      if (q.isEmpty) return true;
      return b.name.toLowerCase().contains(q) ||
          b.code.toLowerCase().contains(q) ||
          b.category.toLowerCase().contains(q);
    }).toList(growable: false);

    final mapCenterDist = widget.currentMapCenter != null
        ? DistanceCalculator.haversineDistance(
            widget.currentMapCenter!,
            widget.campusCenter,
          )
        : null;
    final showCurrentMapCenter =
        mapCenterDist != null && mapCenterDist >= 30.0 && mapCenterDist <= 1500.0;

    return SafeArea(
      top: false,
      child: SizedBox(
        height: availableHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isWide)
              Center(
                child: Container(
                  width: 36.0,
                  height: 3.0,
                  margin: const EdgeInsets.only(top: 10.0, bottom: 6.0),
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
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Origen',
                          style: theme.titleTextStyle,
                        ),
                        if (widget.destinationName != null &&
                            widget.destinationName!.isNotEmpty) ...[
                          const SizedBox(height: 2.0),
                          Text(
                            stripCampusParenthetical(widget.destinationName!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.subtitleTextStyle,
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: Icon(
                      CampusUiIcons.close,
                      size: 18.0,
                      color: theme.textPrimaryColor,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            if (!widget.hasGpsLocation)
              Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 6.0, 16.0, 4.0),
                child: Row(
                  children: [
                    Icon(
                      CampusUiIcons.gpsOff,
                      size: 16.0,
                      color: theme.textSecondaryColor,
                    ),
                    const SizedBox(width: 8.0),
                    Text(
                      'Sin GPS',
                      style: theme.subtitleTextStyle,
                    ),
                  ],
                ),
              ),
            if (widget.hasGpsLocation && widget.userLocation != null)
              ListTile(
                dense: true,
                leading: Icon(
                  CampusUiIcons.gpsFix,
                  color: theme.userLocationColor,
                  size: 18.0,
                ),
                title: Text(
                  'Mi ubicación',
                  style: theme.cardTitleTextStyle,
                ),
                onTap: () => Navigator.of(context).pop(
                  CampusRouteOrigin(
                    location: widget.userLocation!,
                    label: 'Mi ubicación',
                  ),
                ),
              ),
            ListTile(
              dense: true,
              leading: Icon(
                CampusUiIcons.building,
                color: theme.textSecondaryColor,
                size: 18.0,
              ),
              title: Text(
                'Centro del Campus',
                style: theme.cardTitleTextStyle,
              ),
              onTap: () => Navigator.of(context).pop(
                CampusRouteOrigin(
                  location: widget.campusCenter,
                  label: 'Centro del Campus',
                ),
              ),
            ),
            if (showCurrentMapCenter)
              ListTile(
                dense: true,
                leading: Icon(
                  CampusUiIcons.location,
                  color: theme.textSecondaryColor,
                  size: 18.0,
                ),
                title: Text(
                  'Centro actual',
                  style: theme.cardTitleTextStyle,
                ),
                onTap: () => Navigator.of(context).pop(
                  CampusRouteOrigin(
                    location: widget.currentMapCenter!,
                    label: 'Centro actual',
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 6.0, 16.0, 8.0),
              child: TextField(
                controller: _searchController,
                style: TextStyle(
                  fontSize: 13.0,
                  color: theme.textPrimaryColor,
                ),
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Buscar edificio...',
                  hintStyle: theme.subtitleTextStyle,
                  prefixIcon: Icon(
                    CampusUiIcons.search,
                    color: theme.textSecondaryColor,
                    size: 18.0,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            CampusUiIcons.close,
                            color: theme.textSecondaryColor,
                            size: 16.0,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: theme.surfaceMutedColor,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(radius),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(radius),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(radius),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Divider(height: 1.0, color: theme.borderColor.withValues(alpha: 0.6)),
            Expanded(
              child: filteredBuildings.isEmpty
                  ? Center(
                      child: Text(
                        'Sin resultados',
                        style: theme.subtitleTextStyle,
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6.0,
                        vertical: 4.0,
                      ),
                      itemCount: filteredBuildings.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 2.0),
                      itemBuilder: (_, index) {
                        final b = filteredBuildings[index];
                        final loc = b.entrances.isNotEmpty
                            ? b.entrances.first.location
                            : b.center;
                        return ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(radius),
                          ),
                          leading: Icon(
                            CampusUiIcons.categoryIcon(b.category),
                            color: theme.textSecondaryColor,
                            size: 18.0,
                          ),
                          title: Text(
                            stripCampusParenthetical(b.name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.cardTitleTextStyle,
                          ),
                          subtitle: b.code.isNotEmpty
                              ? Text(
                                  b.code,
                                  style: theme.subtitleTextStyle,
                                )
                              : null,
                          onTap: () => Navigator.of(context).pop(
                            CampusRouteOrigin(
                              location: loc,
                              building: b,
                              label: stripCampusParenthetical(b.name),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
