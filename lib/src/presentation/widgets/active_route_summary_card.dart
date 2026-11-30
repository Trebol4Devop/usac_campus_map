import 'package:flutter/material.dart' hide NavigationMode;
import '../../models/campus_route.dart';
import '../../models/navigation_mode.dart';
import '../../models/navigation_tracking_state.dart';
import '../themes/usac_map_theme.dart';

/// Tarjeta compacta de resumen mostrada en la parte inferior durante una navegación activa.
class ActiveRouteSummaryCard extends StatelessWidget {
  final CampusRoute route;
  final String destinationName;
  final NavigationTrackingState? trackingState;
  final VoidCallback onStopNavigation;
  final VoidCallback? onRecenter;
  final UsacMapTheme theme;

  const ActiveRouteSummaryCard({
    super.key,
    required this.route,
    required this.destinationName,
    this.trackingState,
    required this.onStopNavigation,
    this.onRecenter,
    this.theme = const UsacMapTheme(),
  });

  @override
  Widget build(BuildContext context) {
    final remainingMeters =
        trackingState?.remainingDistance ?? route.totalDistance;
    final remainingMinutes = trackingState != null
        ? (trackingState!.remainingDurationSeconds / 60.0).ceil()
        : route.estimatedTimeMinutes.ceil();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 14.0),
        child: Material(
          color: theme.surfaceColor,
          elevation: 8.0,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(20.0),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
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
                              fontSize: 17.0,
                              fontWeight: FontWeight.w800,
                              color: theme.selectedPinColor,
                            ),
                          ),
                          Text(
                            '(${remainingMeters.toStringAsFixed(0)} m)',
                            style: theme.subtitleTextStyle.copyWith(
                              fontSize: 12.5,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7.0,
                              vertical: 2.0,
                            ),
                            decoration: BoxDecoration(
                              color: theme.surfaceMutedColor,
                              borderRadius: BorderRadius.circular(6.0),
                            ),
                            child: Text(
                              _modeLabel(route.mode),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: theme.textPrimaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4.0),
                      Text(
                        'Hacia $destinationName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.subtitleTextStyle,
                      ),
                    ],
                  ),
                ),
                if (onRecenter != null) ...[
                  const SizedBox(width: 8.0),
                  SizedBox(
                    width: 44.0,
                    height: 44.0,
                    child: IconButton(
                      onPressed: onRecenter,
                      style: IconButton.styleFrom(
                        backgroundColor: theme.surfaceMutedColor,
                        foregroundColor: theme.textPrimaryColor,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(theme.controlBorderRadius),
                        ),
                      ),
                      icon: const Icon(Icons.my_location_rounded, size: 20.0),
                      tooltip: 'Centrar ruta',
                    ),
                  ),
                ],
                const SizedBox(width: 8.0),
                SizedBox(
                  height: 44.0,
                  child: FilledButton(
                    onPressed: onStopNavigation,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.red.shade600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12.0),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(theme.controlBorderRadius),
                      ),
                    ),
                    child: const Text(
                      'Finalizar',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
