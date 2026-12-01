import 'package:flutter/material.dart';

import '../../themes/campus_ui_icons.dart';
import '../../themes/usac_map_theme.dart';

/// Chip compacto que muestra la atribución legal obligatoria de la capa de mapa
/// activa y abre un diálogo informativo al tocarlo.
class CampusAttributionChip extends StatelessWidget {
  final String attributionText;
  final String? attributionUrl;
  final UsacMapTheme theme;
  final ValueChanged<String>? onAttributionTap;

  const CampusAttributionChip({
    super.key,
    required this.attributionText,
    this.attributionUrl,
    this.theme = const UsacMapTheme(),
    this.onAttributionTap,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 190.0),
      child: Material(
        color: theme.surfaceColor.withValues(alpha: 0.92),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4.0),
          side: BorderSide(color: theme.borderColor),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(4.0),
          onTap: () => _showAttributionDialog(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 3.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  CampusUiIcons.info,
                  size: 11.0,
                  color: theme.textSecondaryColor,
                ),
                const SizedBox(width: 4.0),
                Flexible(
                  child: Text(
                    attributionText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.0,
                      fontWeight: FontWeight.w500,
                      color: theme.textSecondaryColor,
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

  void _showAttributionDialog(BuildContext context) {
    final url = attributionUrl;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(theme.sheetBorderRadius),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(
          'Atribución',
          style: TextStyle(color: theme.textPrimaryColor),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              attributionText,
              style: TextStyle(color: theme.textPrimaryColor),
            ),
            if (url != null && url.isNotEmpty) ...[
              const SizedBox(height: 8.0),
              SelectableText(
                url,
                style: TextStyle(
                  fontSize: 12.5,
                  color: theme.selectedPinColor,
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (url != null && url.isNotEmpty && onAttributionTap != null)
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                onAttributionTap!(url);
              },
              child: const Text('Abrir enlace'),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}
