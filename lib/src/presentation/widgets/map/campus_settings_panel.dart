import 'package:flutter/material.dart';

import '../../../controllers/usac_campus_map_controller.dart';
import '../../themes/campus_ui_icons.dart';
import '../../themes/usac_map_theme.dart';
import 'campus_responsive.dart';

/// Panel consolidado y plano de configuración sin contenedores ni opciones de prueba.
class CampusSettingsPanel extends StatelessWidget {
  final UsacCampusMapController controller;
  final UsacMapTheme theme;
  final bool showParkingAndAccessLayer;
  final ValueChanged<bool> onToggleParkingLayer;
  final VoidCallback onReportIncidentTap;
  final VoidCallback? onArViewTap;
  final VoidCallback? onPrecacheTap;
  final VoidCallback? onClose;
  final WidgetBuilder? settingsExtraBuilder;
  final bool embedded;
  final String? attributionText;
  final String? attributionUrl;
  final ValueChanged<String>? onAttributionTap;

  const CampusSettingsPanel({
    super.key,
    required this.controller,
    required this.theme,
    required this.showParkingAndAccessLayer,
    required this.onToggleParkingLayer,
    required this.onReportIncidentTap,
    this.onArViewTap,
    this.onPrecacheTap,
    this.onClose,
    this.settingsExtraBuilder,
    this.embedded = false,
    this.attributionText,
    this.attributionUrl,
    this.onAttributionTap,
  });

  static Future<void> show({
    required BuildContext context,
    required UsacCampusMapController controller,
    required UsacMapTheme theme,
    required bool showParkingAndAccessLayer,
    required ValueChanged<bool> onToggleParkingLayer,
    required VoidCallback onReportIncidentTap,
    VoidCallback? onArViewTap,
    VoidCallback? onPrecacheTap,
    WidgetBuilder? settingsExtraBuilder,
    String? attributionText,
    String? attributionUrl,
    ValueChanged<String>? onAttributionTap,
  }) {
    var parkingVisible = showParkingAndAccessLayer;
    return showCampusAdaptivePanel<void>(
      context: context,
      theme: theme,
      dialogMaxWidth: 420.0,
      dialogMaxHeight: 580.0,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => CampusSettingsPanel(
          controller: controller,
          theme: theme,
          showParkingAndAccessLayer: parkingVisible,
          onToggleParkingLayer: (value) {
            onToggleParkingLayer(value);
            setModalState(() => parkingVisible = value);
          },
          onReportIncidentTap: onReportIncidentTap,
          onArViewTap: onArViewTap,
          onPrecacheTap: onPrecacheTap,
          settingsExtraBuilder: settingsExtraBuilder,
          attributionText: attributionText,
          attributionUrl: attributionUrl,
          onAttributionTap: onAttributionTap,
          onClose: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = theme.controlBorderRadius;

    return Material(
      color: theme.surfaceColor,
      shape: embedded
          ? Border(left: BorderSide(color: theme.borderColor))
          : null,
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final activeLayer = controller.mapLayer;

            return Column(
              mainAxisSize: embedded ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!embedded)
                  CampusSheetDragHandle(
                    theme: theme,
                    onClose: onClose ?? () => Navigator.of(context).maybePop(),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16.0, 12.0, 8.0, 6.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Opciones',
                          style: theme.titleTextStyle,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Cerrar',
                        icon: Icon(
                          CampusUiIcons.close,
                          size: 18.0,
                          color: theme.textPrimaryColor,
                        ),
                        onPressed:
                            onClose ?? () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16.0, 6.0, 16.0, 14.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _SettingsLayerTile(
                                label: 'Híbrido',
                                icon: CampusUiIcons.layers,
                                isSelected:
                                    activeLayer == CampusMapLayerType.hybrid,
                                theme: theme,
                                onTap: () => controller
                                    .setMapLayer(CampusMapLayerType.hybrid),
                              ),
                            ),
                            const SizedBox(width: 6.0),
                            Expanded(
                              child: _SettingsLayerTile(
                                label: 'Satélite',
                                icon: CampusUiIcons.satellite,
                                isSelected:
                                    activeLayer == CampusMapLayerType.satellite,
                                theme: theme,
                                onTap: () => controller
                                    .setMapLayer(CampusMapLayerType.satellite),
                              ),
                            ),
                            const SizedBox(width: 6.0),
                            Expanded(
                              child: _SettingsLayerTile(
                                label: 'Calles',
                                icon: CampusUiIcons.streets,
                                isSelected:
                                    activeLayer == CampusMapLayerType.streets,
                                theme: theme,
                                onTap: () => controller
                                    .setMapLayer(CampusMapLayerType.streets),
                              ),
                            ),
                            const SizedBox(width: 6.0),
                            Expanded(
                              child: _SettingsLayerTile(
                                label: 'Offline',
                                icon: CampusUiIcons.offline,
                                isSelected:
                                    activeLayer == CampusMapLayerType.offline,
                                theme: theme,
                                onTap: () => controller
                                    .setMapLayer(CampusMapLayerType.offline),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14.0),
                        _SettingsSwitchRow(
                          icon: CampusUiIcons.parking,
                          label: 'Parqueos',
                          value: showParkingAndAccessLayer,
                          theme: theme,
                          onChanged: onToggleParkingLayer,
                        ),
                        _SettingsSwitchRow(
                          icon: CampusUiIcons.compass,
                          label: 'Brújula',
                          value: controller.followUserHeading,
                          theme: theme,
                          onChanged: controller.setFollowUserHeading,
                        ),
                        const SizedBox(height: 10.0),
                        Wrap(
                          spacing: 12.0,
                          runSpacing: 4.0,
                          children: [
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: theme.textPrimaryColor,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8.0,
                                  horizontal: 6.0,
                                ),
                              ),
                              icon: const Icon(CampusUiIcons.alert, size: 17),
                              label: const Text(
                                'Reportar alerta',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onPressed: () {
                                if (!embedded) {
                                  onClose?.call();
                                }
                                onReportIncidentTap();
                              },
                            ),
                            if (onArViewTap != null)
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: theme.textPrimaryColor,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8.0,
                                    horizontal: 6.0,
                                  ),
                                ),
                                icon: const Icon(CampusUiIcons.ar, size: 17),
                                label: const Text(
                                  'Vista AR',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                onPressed: () {
                                  if (!embedded) {
                                    onClose?.call();
                                  }
                                  onArViewTap!();
                                },
                              ),
                          ],
                        ),
                        if (settingsExtraBuilder != null) ...[
                          const SizedBox(height: 10.0),
                          settingsExtraBuilder!(context),
                        ],
                        if (attributionText != null &&
                            attributionText!.isNotEmpty) ...[
                          const SizedBox(height: 12.0),
                          InkWell(
                            borderRadius: BorderRadius.circular(radius),
                            onTap: attributionUrl != null &&
                                    attributionUrl!.isNotEmpty &&
                                    onAttributionTap != null
                                ? () => onAttributionTap!(attributionUrl!)
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 4.0,
                                horizontal: 2.0,
                              ),
                              child: Text(
                                attributionText!,
                                style: theme.subtitleTextStyle.copyWith(
                                  fontSize: 11.0,
                                  color: theme.textSecondaryColor
                                      .withValues(alpha: 0.75),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final UsacMapTheme theme;
  final ValueChanged<bool> onChanged;

  const _SettingsSwitchRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.theme,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        children: [
          Icon(icon, size: 17.0, color: theme.textSecondaryColor),
          const SizedBox(width: 10.0),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.0,
                fontWeight: FontWeight.w500,
                color: theme.textPrimaryColor,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: theme.primaryColor,
            activeThumbColor: theme.onPrimaryColor,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _SettingsLayerTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final UsacMapTheme theme;
  final VoidCallback onTap;

  const _SettingsLayerTile({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected ? theme.primaryColor : theme.surfaceMutedColor;
    final fgColor =
        isSelected ? theme.onPrimaryColor : theme.textPrimaryColor;
    final radius = theme.controlBorderRadius;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9.0, horizontal: 4.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18.0, color: fgColor),
              const SizedBox(height: 4.0),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w600,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
