import 'package:flutter/material.dart' hide NavigationMode;

import '../../models/campus_route.dart';
import '../../models/navigation_mode.dart';
import '../../models/navigation_tracking_state.dart';
import '../themes/campus_ui_icons.dart';
import '../themes/usac_map_theme.dart';
import 'map/campus_responsive.dart';

/// Tarjeta compacta de resumen mostrada en la parte inferior durante una navegación activa.
class ActiveRouteSummaryCard extends StatelessWidget {
  final CampusRoute route;
  final String destinationName;
  final NavigationTrackingState? trackingState;
  final VoidCallback onStopNavigation;
  final VoidCallback? onRecenter;
  final UsacMapTheme theme;
  final bool flushBottom;

  const ActiveRouteSummaryCard({
    super.key,
    required this.route,
    required this.destinationName,
    this.trackingState,
    required this.onStopNavigation,
    this.onRecenter,
    this.theme = const UsacMapTheme(),
    this.flushBottom = false,
  });

  @override
  Widget build(BuildContext context) {
    final remainingMeters =
        trackingState?.remainingDistance ?? route.totalDistance;
    final remainingMinutes = trackingState != null
        ? (trackingState!.remainingDurationSeconds / 60.0).ceil()
        : route.estimatedTimeMinutes.ceil();
    final radius = theme.controlBorderRadius;

    final cardContent = Material(
      color: theme.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: flushBottom
            ? BorderRadius.zero
            : BorderRadius.circular(theme.sheetBorderRadius),
        side: BorderSide(color: theme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6.0,
                    runSpacing: 4.0,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '$remainingMinutes min',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: theme.primaryColor,
                        ),
                      ),
                      Text(
                        '· ${remainingMeters.toStringAsFixed(0)} m',
                        style: theme.subtitleTextStyle.copyWith(
                          fontSize: 12.0,
                        ),
                      ),
                      Text(
                        '· ${_modeLabel(route.mode)}',
                        style: TextStyle(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w700,
                          color: theme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3.0),
                  Text(
                    stripCampusParenthetical(destinationName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.subtitleTextStyle,
                  ),
                ],
              ),
            ),
            if (onRecenter != null) ...[
              const SizedBox(width: 4.0),
              IconButton(
                onPressed: onRecenter,
                color: theme.textPrimaryColor,
                icon: const Icon(CampusUiIcons.location, size: 18.0),
                tooltip: 'Centrar',
              ),
            ],
            const SizedBox(width: 8.0),
            SizedBox(
              height: 40.0,
              child: FilledButton(
                onPressed: onStopNavigation,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade600,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(radius),
                  ),
                ),
                child: const Text(
                  'Finalizar',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.0),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return SafeArea(
      top: false,
      child: flushBottom
          ? cardContent
          : Padding(
              padding: const EdgeInsets.fromLTRB(12.0, 0.0, 12.0, 12.0),
              child: cardContent,
            ),
    );
  }

  String _modeLabel(NavigationMode mode) {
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
