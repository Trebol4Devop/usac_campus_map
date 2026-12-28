import 'dart:math' as math;

import 'package:flutter/material.dart' hide NavigationMode;
import 'package:latlong2/latlong.dart';

import '../../engine/campus_community_repository.dart';
import '../../models/campus_building.dart';
import '../../models/campus_poi.dart';
import '../../models/navigation_mode.dart';
import '../../models/rating_classification.dart';
import '../themes/campus_ui_icons.dart';
import '../themes/usac_map_theme.dart';
import 'community_reviews_view.dart';
import 'map/campus_responsive.dart';
import 'rating_classification_badge.dart';

class PoiDetailSheet extends StatefulWidget {
  final CampusBuilding? building;
  final CampusPoi? poi;
  final int currentFloor;
  final LatLng? userLocation;
  final UsacMapTheme theme;
  final void Function(NavigationMode mode)? onNavigate;
  final void Function(NavigationMode mode)? onNavigateWithCustomOrigin;
  final ValueChanged<int>? onFloorSelected;
  final VoidCallback? onClose;
  final CampusCommunityRepository? communityRepository;
  final int initialTabIndex;
  final Widget? footer;
  final bool embedded;
  final bool hasCoveredPaths;

  const PoiDetailSheet({
    super.key,
    this.building,
    this.poi,
    this.currentFloor = 1,
    this.userLocation,
    this.theme = const UsacMapTheme(),
    this.onNavigate,
    this.onNavigateWithCustomOrigin,
    this.onFloorSelected,
    this.onClose,
    this.communityRepository,
    this.initialTabIndex = 0,
    this.footer,
    this.embedded = false,
    this.hasCoveredPaths = true,
  });

  static Future<void> show({
    required BuildContext context,
    CampusBuilding? building,
    CampusPoi? poi,
    int currentFloor = 1,
    LatLng? userLocation,
    UsacMapTheme theme = const UsacMapTheme(),
    void Function(NavigationMode mode)? onNavigate,
    void Function(NavigationMode mode)? onNavigateWithCustomOrigin,
    ValueChanged<int>? onFloorSelected,
    CampusCommunityRepository? communityRepository,
    int initialTabIndex = 0,
    Widget? footer,
    bool hasCoveredPaths = true,
  }) {
    return showCampusAdaptivePanel<void>(
      context: context,
      theme: theme,
      dialogMaxWidth: 480.0,
      dialogMaxHeight: 460.0,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          var modalFloor = currentFloor;
          return PoiDetailSheet(
            building: building,
            poi: poi,
            currentFloor: modalFloor,
            userLocation: userLocation,
            theme: theme,
            onNavigate: onNavigate,
            onNavigateWithCustomOrigin: onNavigateWithCustomOrigin,
            onFloorSelected: onFloorSelected == null
                ? null
                : (level) {
                    onFloorSelected(level);
                    setModalState(() => modalFloor = level);
                  },
            onClose: () => Navigator.of(ctx).pop(),
            communityRepository: communityRepository,
            initialTabIndex: initialTabIndex,
            footer: footer,
            hasCoveredPaths: hasCoveredPaths,
          );
        },
      ),
    );
  }

  @override
  State<PoiDetailSheet> createState() => _PoiDetailSheetState();
}

class _PoiDetailSheetState extends State<PoiDetailSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late CampusCommunityRepository _communityRepo;
  late int _localFloor;

  @override
  void initState() {
    super.initState();
    _localFloor = widget.currentFloor;
    _communityRepo =
        widget.communityRepository ?? CampusCommunityRepository.instance;
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
  }

  @override
  void didUpdateWidget(covariant PoiDetailSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentFloor != oldWidget.currentFloor) {
      _localFloor = widget.currentFloor;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String get _targetId =>
      widget.poi?.id ?? widget.building?.id ?? 'lugar_general';
  String get _targetName => stripCampusParenthetical(
        widget.poi?.name ?? widget.building?.name ?? 'Detalles',
      );
  String get _targetCategory =>
      widget.poi?.category ?? widget.building?.category ?? '';
  String get _targetType => widget.poi != null ? 'poi' : 'building';

  RatingClassificationConfig get _classification =>
      _communityRepo.getClassification(_targetCategory);

  @override
  Widget build(BuildContext context) {
    final title = _targetName;
    final category = _targetCategory;
    final radius = widget.theme.controlBorderRadius;
    final activeFloor = widget.onFloorSelected != null
        ? widget.currentFloor
        : _localFloor;

    final floorPois = (widget.building?.floors ?? [])
        .where((f) => f.level == activeFloor)
        .expand((f) => f.pois)
        .toList();

    final aggregate = _communityRepo.getAggregate(
      _targetId,
      category: _targetCategory,
    );

    final mediaHeight = MediaQuery.of(context).size.height;
    final tabView = TabBarView(
      controller: _tabController,
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 18.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (floorPois.isNotEmpty) ...[
                Wrap(
                  spacing: 8.0,
                  runSpacing: 6.0,
                  children: floorPois.map((p) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9.0,
                        vertical: 5.0,
                      ),
                      decoration: BoxDecoration(
                        color: widget.theme.surfaceMutedColor,
                        borderRadius: BorderRadius.circular(radius),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CampusUiIcons.categoryIcon(p.category),
                            size: 13.5,
                            color: widget.theme.textSecondaryColor,
                          ),
                          const SizedBox(width: 5.0),
                          Text(
                            stripCampusParenthetical(p.name),
                            style: TextStyle(
                              fontSize: 12.0,
                              fontWeight: FontWeight.w500,
                              color: widget.theme.textPrimaryColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14.0),
              ],
              if (widget.building?.entrances.isNotEmpty ?? false) ...[
                Text(
                  'Accesos',
                  style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w600,
                    color: widget.theme.textSecondaryColor,
                  ),
                ),
                const SizedBox(height: 6.0),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 6.0,
                  children: widget.building!.entrances.map((e) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9.0,
                        vertical: 5.0,
                      ),
                      decoration: BoxDecoration(
                        color: widget.theme.surfaceMutedColor,
                        borderRadius: BorderRadius.circular(radius),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CampusUiIcons.door,
                            size: 13.5,
                            color: widget.theme.textSecondaryColor,
                          ),
                          const SizedBox(width: 5.0),
                          Text(
                            stripCampusParenthetical(e.name),
                            style: TextStyle(
                              fontSize: 12.0,
                              color: widget.theme.textPrimaryColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12.0),
              ],
              if (widget.footer != null) ...[
                const SizedBox(height: 4.0),
                widget.footer!,
              ],
            ],
          ),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16.0, 14.0, 16.0, 20.0),
          child: CommunityReviewsView(
            targetId: _targetId,
            targetName: _targetName,
            targetType: _targetType,
            targetCategory: _targetCategory,
            theme: widget.theme,
            repository: _communityRepo,
          ),
        ),
      ],
    );

    final subtitleParts = <String>[
      if (widget.building != null && widget.building!.floorsCount > 1)
        '${widget.building!.floorsCount} niveles',
    ];

    final content = SafeArea(
      top: false,
      child: Column(
        mainAxisSize: widget.embedded ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.embedded)
            CampusSheetDragHandle(
              theme: widget.theme,
              onClose: widget.onClose ?? () => Navigator.of(context).maybePop(),
            )
          else
            const SizedBox(height: 12.0),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2.0),
                  child: Icon(
                    CampusUiIcons.categoryIcon(category),
                    color: widget.theme.primaryColor,
                    size: 20.0,
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16.0,
                          fontWeight: FontWeight.w700,
                          color: widget.theme.textPrimaryColor,
                        ),
                      ),
                      if (subtitleParts.isNotEmpty ||
                          aggregate.totalReviews > 0) ...[
                        const SizedBox(height: 3.0),
                        Wrap(
                          spacing: 8.0,
                          runSpacing: 4.0,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (subtitleParts.isNotEmpty)
                              Text(
                                subtitleParts.join(' · '),
                                style: TextStyle(
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.w500,
                                  color: widget.theme.textSecondaryColor,
                                ),
                              ),
                            if (_classification.tiers.isNotEmpty &&
                                aggregate.totalReviews > 0)
                              RatingClassificationBadge(
                                averageRating: aggregate.averageRating,
                                config: _classification,
                                compact: true,
                              )
                            else if (aggregate.totalReviews > 0)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    CampusUiIcons.starFilled,
                                    size: 13.0,
                                    color: Colors.amber.shade700,
                                  ),
                                  const SizedBox(width: 3.0),
                                  Text(
                                    aggregate.averageRating.toStringAsFixed(1),
                                    style: TextStyle(
                                      fontSize: 12.0,
                                      fontWeight: FontWeight.w700,
                                      color: widget.theme.textPrimaryColor,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.onClose != null || !widget.embedded)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Cerrar',
                    icon: Icon(
                      CampusUiIcons.close,
                      size: 18.0,
                      color: widget.theme.textPrimaryColor,
                    ),
                    onPressed:
                        widget.onClose ?? () => Navigator.of(context).pop(),
                  ),
              ],
            ),
          ),
          // Acción principal limpia: los modos se eligen en la barra de ruta
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 4.0),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: widget.theme.primaryColor,
                foregroundColor: widget.theme.onPrimaryColor,
                padding: const EdgeInsets.symmetric(vertical: 10.0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.0),
                ),
              ),
              icon: const Icon(CampusUiIcons.walk, size: 17.0),
              label: const Text(
                'Cómo llegar',
                style: TextStyle(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () {
                widget.onNavigate?.call(NavigationMode.pedestrian);
              },
            ),
          ),
          const SizedBox(height: 4.0),
          TabBar(
            controller: _tabController,
            labelColor: widget.theme.primaryColor,
            unselectedLabelColor: widget.theme.textSecondaryColor,
            indicatorColor: widget.theme.primaryColor,
            indicatorWeight: 2.0,
            dividerColor: Colors.transparent,
            labelStyle: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
            tabs: [
              const Tab(text: 'Detalles'),
              Tab(
                text: aggregate.totalReviews > 0
                    ? 'Reseñas · ${aggregate.totalReviews}'
                    : 'Reseñas',
              ),
            ],
          ),
          if (widget.embedded)
            Expanded(child: tabView)
          else
            Flexible(child: tabView),
        ],
      ),
    );

    if (widget.embedded) {
      return ColoredBox(
        color: widget.theme.surfaceColor,
        child: content,
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: math.min(mediaHeight * 0.48, 380.0),
      ),
      child: Material(
        color: widget.theme.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(widget.theme.sheetBorderRadius),
          ),
          side: BorderSide(color: widget.theme.borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }
}
