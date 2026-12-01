import 'package:flutter/material.dart';

import '../../../controllers/usac_campus_map_controller.dart';
import '../../themes/campus_ui_icons.dart';
import '../../themes/usac_map_theme.dart';
import 'campus_responsive.dart';

/// Modal adaptativo plano para seleccionar la capa cartográfica.
class CampusLayersSheet {
  const CampusLayersSheet._();

  static Future<void> show({
    required BuildContext context,
    required UsacCampusMapController controller,
    required UsacMapTheme theme,
    VoidCallback? onPrecacheTap,
  }) {
    final isWide = MediaQuery.sizeOf(context).width >= 640.0;

    return showCampusAdaptivePanel<void>(
      context: context,
      theme: theme,
      dialogMaxWidth: 420.0,
      dialogMaxHeight: 280.0,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final activeLayer = controller.mapLayer;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16.0, 10.0, 16.0, 16.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!isWide)
                      Center(
                        child: Container(
                          width: 36.0,
                          height: 3.0,
                          margin: const EdgeInsets.only(bottom: 10.0),
                          decoration: BoxDecoration(
                            color: theme.borderColor,
                            borderRadius: BorderRadius.circular(2.0),
                          ),
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Capas',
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
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8.0),
                    Row(
                      children: [
                        Expanded(
                          child: _LayerOptionTile(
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
                          child: _LayerOptionTile(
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
                          child: _LayerOptionTile(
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
                          child: _LayerOptionTile(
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
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _LayerOptionTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final UsacMapTheme theme;
  final VoidCallback onTap;

  const _LayerOptionTile({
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
          padding: const EdgeInsets.symmetric(vertical: 9.0, horizontal: 6.0),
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
