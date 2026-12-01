import 'dart:math' as math;

import 'package:flutter/material.dart' hide NavigationMode;

import '../../models/campus_route.dart';
import '../../models/navigation_mode.dart';
import '../../models/navigation_tracking_state.dart';
import '../themes/campus_ui_icons.dart';
import '../themes/usac_map_theme.dart';
import 'map/campus_responsive.dart';

class TurnByTurnBanner extends StatelessWidget {
  final CampusRoute route;
  final VoidCallback onClose;
  final UsacMapTheme theme;
  final NavigationTrackingState? trackingState;
  final bool flushTop;

  const TurnByTurnBanner({
    super.key,
    required this.route,
    required this.onClose,
    this.theme = const UsacMapTheme(),
    this.trackingState,
    this.flushTop = false,
  });

  void _showStepsSheet(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 640.0;
    final radius = theme.controlBorderRadius;

    showCampusAdaptivePanel<void>(
      context: context,
      theme: theme,
      dialogMaxWidth: 460.0,
      dialogMaxHeight: 540.0,
      builder: (ctx) {
        final height = math.min(MediaQuery.of(ctx).size.height * 0.72, 520.0);
        return SafeArea(
          top: false,
          child: SizedBox(
            height: height,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    children: [
                      Expanded(
                        child: Text(
                          'Pasos · ${route.steps.length}',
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
                    itemCount: route.steps.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 2.0),
                    itemBuilder: (_, index) {
                      final step = route.steps[index];
                      final isCurrent =
                          trackingState?.currentStepIndex == index;
                      return ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(radius),
                        ),
                        selected: isCurrent,
                        selectedTileColor:
                            theme.primaryColor.withValues(alpha: 0.08),
                        leading: Icon(
                          _getStepIcon(step.type),
                          size: 17.0,
                          color: isCurrent
                              ? theme.primaryColor
                              : theme.textSecondaryColor,
                        ),
                        title: Text(
                          stripCampusParenthetical(step.instruction),
                          style: theme.cardTitleTextStyle.copyWith(
                            color: isCurrent
                                ? theme.primaryColor
                                : theme.textPrimaryColor,
                          ),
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
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeStep = trackingState?.currentStep ??
        (route.steps.isNotEmpty ? route.steps.first : null);

    final instruction = trackingState?.hasArrived == true
        ? 'Ha llegado a su destino'
        : (trackingState?.isOffRoute == true
            ? 'Fuera de ruta. Recalculando...'
            : (activeStep?.instruction ?? 'Siga la ruta trazada'));

    final displayDistance = trackingState != null
        ? trackingState!.remainingDistance
        : route.totalDistance;

    final displayMinutes = trackingState != null
        ? (trackingState!.remainingDurationSeconds / 60.0).ceil()
        : route.estimatedTimeMinutes.ceil();

    final fg = theme.onPrimaryColor;
    final fgMuted = theme.onPrimaryColor.withValues(alpha: 0.78);
    final radius = theme.controlBorderRadius;

    final banner = Material(
      color: theme.primaryColor,
      shape: RoundedRectangleBorder(
        borderRadius:
            flushTop ? BorderRadius.zero : BorderRadius.circular(radius),
        side: BorderSide(color: theme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap:
                    route.steps.isEmpty ? null : () => _showStepsSheet(context),
                borderRadius: BorderRadius.circular(radius),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                  child: Row(
                    children: [
                      Icon(
                        _getStepIcon(activeStep?.type),
                        color: fg,
                        size: 22.0,
                      ),
                      const SizedBox(width: 12.0),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              stripCampusParenthetical(instruction),
                              style: TextStyle(
                                color: fg,
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3.0),
                            Wrap(
                              spacing: 6.0,
                              runSpacing: 2.0,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  '${displayDistance.toStringAsFixed(0)} m',
                                  style: TextStyle(
                                    color: fgMuted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text('•', style: TextStyle(color: fgMuted)),
                                Text(
                                  '~$displayMinutes min',
                                  style: TextStyle(
                                    color: fgMuted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text('•', style: TextStyle(color: fgMuted)),
                                Text(
                                  _getModeLabel(route.mode),
                                  style: TextStyle(
                                    color: fg,
                                    fontSize: 12.0,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (route.steps.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 4.0),
                          child: Icon(
                            CampusUiIcons.stepsList,
                            color: fgMuted,
                            size: 18.0,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              icon: Icon(CampusUiIcons.close, color: fgMuted, size: 18.0),
              onPressed: onClose,
              tooltip: 'Cerrar navegación',
            ),
          ],
        ),
      ),
    );

    return SafeArea(
      top: true,
      bottom: false,
      child: flushTop
          ? banner
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
              child: banner,
            ),
    );
  }

  IconData _getStepIcon(String? type) {
    switch (type) {
      case 'stairs':
        return CampusUiIcons.stairs;
      case 'covered':
        return CampusUiIcons.covered;
      case 'roadway':
        return CampusUiIcons.vehicle;
      case 'arrive':
        return CampusUiIcons.arrive;
      default:
        return CampusUiIcons.walk;
    }
  }

  String _getModeLabel(NavigationMode mode) {
    switch (mode) {
      case NavigationMode.accessible:
        return 'Accesible';
      case NavigationMode.covered:
        return 'Techado';
      case NavigationMode.vehicle:
        return 'Vehicular';
      case NavigationMode.pedestrian:
        return 'Peatonal';
    }
  }
}
