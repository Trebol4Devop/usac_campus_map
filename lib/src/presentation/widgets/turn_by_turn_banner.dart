import 'package:flutter/material.dart' hide NavigationMode;

import '../../models/campus_route.dart';
import '../../models/navigation_mode.dart';
import '../../models/navigation_tracking_state.dart';
import '../themes/campus_ui_icons.dart';
import '../themes/usac_map_theme.dart';
import 'map/campus_responsive.dart';

class TurnByTurnBanner extends StatelessWidget {
  final CampusRoute route;
  final VoidCallback? onClose;
  final UsacMapTheme theme;
  final NavigationTrackingState? trackingState;
  final bool flushTop;
  final bool showRouteMetrics;
  final bool showLeadingIcon;

  const TurnByTurnBanner({
    super.key,
    required this.route,
    this.onClose,
    this.theme = const UsacMapTheme(),
    this.trackingState,
    this.flushTop = false,
    this.showRouteMetrics = true,
    this.showLeadingIcon = true,
  });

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

    final showStepDistance = !showRouteMetrics &&
        activeStep != null &&
        activeStep.distance > 0 &&
        trackingState?.hasArrived != true &&
        trackingState?.isOffRoute != true;

    final fg = theme.onPrimaryColor;
    final fgMuted = theme.onPrimaryColor.withValues(alpha: 0.78);
    final radius = theme.controlBorderRadius;

    final banner = Material(
      color: theme.primaryColor,
      shape: RoundedRectangleBorder(
        borderRadius:
            flushTop ? BorderRadius.zero : BorderRadius.circular(radius),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
        child: Row(
          children: [
            if (showLeadingIcon) ...[
              Icon(
                _getStepIcon(activeStep?.type),
                color: fg,
                size: 22.0,
              ),
              const SizedBox(width: 12.0),
            ],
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
                  if (showRouteMetrics) ...[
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
                ],
              ),
            ),
            if (showStepDistance) ...[
              const SizedBox(width: 10.0),
              Text(
                '${activeStep.distance.toStringAsFixed(0)} m',
                style: TextStyle(
                  color: fgMuted,
                  fontSize: 13.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            if (onClose != null)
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
              padding:
                  const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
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
