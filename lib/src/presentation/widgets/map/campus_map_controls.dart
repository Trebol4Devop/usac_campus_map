import 'dart:math' as math;

import 'package:flutter/material.dart' hide NavigationMode;

import '../../../models/navigation_mode.dart';
import '../../themes/campus_ui_icons.dart';
import '../../themes/usac_map_theme.dart';

/// Botón cuadrado con esquinas arquitectónicas (`controlBorderRadius` por defecto `6 px`).
class CampusFloatingIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final UsacMapTheme theme;
  final bool isHighlighted;
  final double size;

  const CampusFloatingIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.theme,
    this.isHighlighted = false,
    this.size = 40.0,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isHighlighted ? theme.chipActiveColor : theme.surfaceColor;
    final fgColor =
        isHighlighted ? theme.onChipActiveColor : theme.textPrimaryColor;
    final radius = theme.controlBorderRadius;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(radius),
        elevation: 1.5,
        shadowColor: Colors.black26,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: 19.0, color: fgColor),
          ),
        ),
      ),
    );
  }
}

/// Columna ergonómica derecha con únicamente controles esenciales sobre el mapa:
/// configuración (opcional en escritorio/tableta), centrar ubicación, brújula
/// condicional al rotar y bloque compacto de zoom +/-.
class CampusMapControls extends StatelessWidget {
  final UsacMapTheme theme;
  final bool isParkingLayerHighlighted;
  final bool isLayersButtonHighlighted;
  final bool isCompassHeadingUp;
  final bool isSettingsHighlighted;
  final bool showZoomControls;
  final double mapRotationDegrees;
  final VoidCallback? onLocationTap;
  final VoidCallback? onCompassTap;
  final VoidCallback? onToggleParkingLayer;
  final VoidCallback? onOpenLayersSheet;
  final VoidCallback? onOpenSettingsTap;
  final VoidCallback? onReportIncidentTap;
  final VoidCallback? onArViewTap;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  const CampusMapControls({
    super.key,
    required this.theme,
    this.isParkingLayerHighlighted = false,
    this.isLayersButtonHighlighted = false,
    this.isCompassHeadingUp = false,
    this.isSettingsHighlighted = false,
    this.showZoomControls = true,
    this.mapRotationDegrees = 0.0,
    this.onLocationTap,
    this.onCompassTap,
    this.onToggleParkingLayer,
    this.onOpenLayersSheet,
    this.onOpenSettingsTap,
    this.onReportIncidentTap,
    this.onArViewTap,
    required this.onZoomIn,
    required this.onZoomOut,
  });

  @override
  Widget build(BuildContext context) {
    final radius = theme.controlBorderRadius;
    final showCompass = onCompassTap != null &&
        (mapRotationDegrees.abs() > 1.0 || isCompassHeadingUp);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onOpenSettingsTap != null) ...[
          CampusFloatingIconButton(
            icon: CampusUiIcons.sliders,
            tooltip: 'Configuración',
            theme: theme,
            isHighlighted: isSettingsHighlighted,
            onTap: onOpenSettingsTap!,
          ),
          const SizedBox(height: 8.0),
        ],
        if (onLocationTap != null) ...[
          CampusFloatingIconButton(
            icon: CampusUiIcons.location,
            tooltip: 'Mi ubicación',
            theme: theme,
            onTap: onLocationTap!,
          ),
        ],
        if (showCompass) ...[
          const SizedBox(height: 8.0),
          Tooltip(
            message: isCompassHeadingUp ? 'Norte' : 'Brújula',
            child: Material(
              color: isCompassHeadingUp
                  ? theme.chipActiveColor
                  : theme.surfaceColor,
              borderRadius: BorderRadius.circular(radius),
              elevation: 1.5,
              shadowColor: Colors.black26,
              child: InkWell(
                onTap: onCompassTap,
                borderRadius: BorderRadius.circular(radius),
                child: SizedBox(
                  width: 40.0,
                  height: 40.0,
                  child: Transform.rotate(
                    angle: mapRotationDegrees * math.pi / 180.0,
                    child: Icon(
                      CampusUiIcons.compass,
                      size: 19.0,
                      color: isCompassHeadingUp
                          ? theme.onChipActiveColor
                          : theme.textPrimaryColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        if (onToggleParkingLayer != null) ...[
          const SizedBox(height: 8.0),
          CampusFloatingIconButton(
            icon: CampusUiIcons.parking,
            tooltip: 'Parqueos',
            theme: theme,
            isHighlighted: isParkingLayerHighlighted,
            onTap: onToggleParkingLayer!,
          ),
        ],
        if (onOpenLayersSheet != null) ...[
          const SizedBox(height: 8.0),
          CampusFloatingIconButton(
            icon: CampusUiIcons.layers,
            tooltip: 'Capas',
            theme: theme,
            isHighlighted: isLayersButtonHighlighted,
            onTap: onOpenLayersSheet!,
          ),
        ],
        if (onReportIncidentTap != null) ...[
          const SizedBox(height: 8.0),
          CampusFloatingIconButton(
            icon: CampusUiIcons.alert,
            tooltip: 'Reportar alerta',
            theme: theme,
            onTap: onReportIncidentTap!,
          ),
        ],
        if (onArViewTap != null) ...[
          const SizedBox(height: 8.0),
          CampusFloatingIconButton(
            icon: CampusUiIcons.ar,
            tooltip: 'Vista AR',
            theme: theme,
            onTap: onArViewTap!,
          ),
        ],
        if (showZoomControls) ...[
          const SizedBox(height: 8.0),
          Material(
            color: theme.surfaceColor,
            borderRadius: BorderRadius.circular(radius),
            elevation: 1.5,
            shadowColor: Colors.black26,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 40.0,
                  height: 40.0,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      CampusUiIcons.zoomIn,
                      size: 18.0,
                      color: theme.textPrimaryColor,
                    ),
                    tooltip: 'Acercar',
                    onPressed: onZoomIn,
                  ),
                ),
                Container(
                  width: 24.0,
                  height: 1.0,
                  color: theme.borderColor.withValues(alpha: 0.6),
                ),
                SizedBox(
                  width: 40.0,
                  height: 40.0,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      CampusUiIcons.zoomOut,
                      size: 18.0,
                      color: theme.textPrimaryColor,
                    ),
                    tooltip: 'Alejar',
                    onPressed: onZoomOut,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Selector compacto de modo de transporte durante una ruta activa.
class CampusNavigationModeSelector extends StatelessWidget {
  final NavigationMode activeMode;
  final UsacMapTheme theme;
  final ValueChanged<NavigationMode> onModeSelected;
  final bool hasCoveredPaths;

  const CampusNavigationModeSelector({
    super.key,
    required this.activeMode,
    required this.theme,
    required this.onModeSelected,
    this.hasCoveredPaths = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = theme.controlBorderRadius;

    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        color: theme.surfaceColor,
        borderRadius: BorderRadius.circular(radius),
        elevation: 1.5,
        shadowColor: Colors.black26,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5.0, vertical: 5.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _modeIconButton(
                mode: NavigationMode.pedestrian,
                icon: CampusUiIcons.walk,
                tooltip: 'A pie',
              ),
              const SizedBox(width: 4.0),
              _modeIconButton(
                mode: NavigationMode.covered,
                icon: CampusUiIcons.covered,
                tooltip: hasCoveredPaths
                    ? 'Ruta techada'
                    : 'Ruta techada no disponible',
                enabled: hasCoveredPaths,
              ),
              const SizedBox(width: 4.0),
              _modeIconButton(
                mode: NavigationMode.accessible,
                icon: CampusUiIcons.accessible,
                tooltip: 'Ruta accesible',
              ),
              const SizedBox(width: 4.0),
              _modeIconButton(
                mode: NavigationMode.vehicle,
                icon: CampusUiIcons.vehicle,
                tooltip: 'En vehículo',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeIconButton({
    required NavigationMode mode,
    required IconData icon,
    required String tooltip,
    bool enabled = true,
  }) {
    final isSelected = activeMode == mode;
    final radius = (theme.controlBorderRadius - 2.0).clamp(2.0, 8.0);
    final iconColor = !enabled
        ? theme.textSecondaryColor.withValues(alpha: 0.4)
        : (isSelected ? theme.onChipActiveColor : theme.textPrimaryColor);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? () => onModeSelected(mode) : null,
          borderRadius: BorderRadius.circular(radius),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 36.0,
            height: 36.0,
            decoration: BoxDecoration(
              color: isSelected ? theme.chipActiveColor : Colors.transparent,
              borderRadius: BorderRadius.circular(radius),
            ),
            child: Icon(
              icon,
              size: 18.0,
              color: iconColor,
            ),
          ),
        ),
      ),
    );
  }
}
