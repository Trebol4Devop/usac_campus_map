import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../models/campus_incident.dart';
import '../../themes/campus_ui_icons.dart';
import '../../themes/usac_map_theme.dart';
import 'campus_responsive.dart';

typedef IncidentSubmitCallback = Future<void> Function(
  CampusIncidentType type,
  String title,
  String? description,
);

/// Panel adaptativo (diálogo en PC/tableta o hoja en móvil) para reportar
/// alertas comunitarias en tiempo real tipo Waze.
class CampusIncidentReportSheet {
  const CampusIncidentReportSheet._();

  static Future<void> show({
    required BuildContext context,
    required LatLng targetLocation,
    required UsacMapTheme theme,
    required IncidentSubmitCallback onSubmit,
  }) {
    var selectedType = CampusIncidentType.closure;
    final titleController = TextEditingController();
    final descController = TextEditingController();
    final radius = theme.controlBorderRadius;
    final isWide = MediaQuery.sizeOf(context).width >= 640.0;

    return showCampusAdaptivePanel<void>(
      context: context,
      theme: theme,
      dialogMaxWidth: 440.0,
      dialogMaxHeight: 540.0,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(18.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isWide)
                    Center(
                      child: Container(
                        width: 36.0,
                        height: 3.0,
                        margin: const EdgeInsets.only(bottom: 12.0),
                        decoration: BoxDecoration(
                          color: theme.borderColor,
                          borderRadius: BorderRadius.circular(2.0),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Icon(
                        CampusUiIcons.alert,
                        size: 18.0,
                        color: theme.textPrimaryColor,
                      ),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: Text(
                          'Reportar alerta',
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
                  const SizedBox(height: 12.0),
                  Wrap(
                    spacing: 6.0,
                    runSpacing: 6.0,
                    children: CampusIncidentType.values.map((t) {
                      final isSelected = selectedType == t;
                      return ChoiceChip(
                        label: Text(
                          t.label,
                          style: TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? theme.onChipActiveColor
                                : theme.textPrimaryColor,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: theme.chipActiveColor,
                        backgroundColor: theme.chipInactiveColor,
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(radius),
                        ),
                        onSelected: (_) {
                          setModalState(() => selectedType = t);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14.0),
                  TextField(
                    controller: titleController,
                    style: TextStyle(color: theme.textPrimaryColor),
                    decoration: InputDecoration(
                      labelText: 'Título',
                      hintText: selectedType.label,
                      labelStyle: theme.subtitleTextStyle,
                      hintStyle: theme.subtitleTextStyle,
                      filled: true,
                      fillColor: theme.surfaceMutedColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radius),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radius),
                        borderSide: BorderSide.none,
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  TextField(
                    controller: descController,
                    style: TextStyle(color: theme.textPrimaryColor),
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Detalles',
                      hintText: 'Ej. Paso bloqueado',
                      labelStyle: theme.subtitleTextStyle,
                      hintStyle: theme.subtitleTextStyle,
                      filled: true,
                      fillColor: theme.surfaceMutedColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radius),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radius),
                        borderSide: BorderSide.none,
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 16.0),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.primaryColor,
                      foregroundColor: theme.onPrimaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 13.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(radius),
                      ),
                    ),
                    icon: const Icon(CampusUiIcons.megaphone, size: 18.0),
                    label: const Text(
                      'Publicar',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: () async {
                      final effectiveTitle =
                          titleController.text.trim().isNotEmpty
                              ? titleController.text.trim()
                              : selectedType.label;
                      await onSubmit(
                        selectedType,
                        effectiveTitle,
                        descController.text,
                      );
                      if (modalCtx.mounted) {
                        Navigator.of(modalCtx).pop();
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      titleController.dispose();
      descController.dispose();
    });
  }
}

/// Diálogo informativo al tocar un pin de incidente en el mapa.
class CampusIncidentDetailDialog {
  const CampusIncidentDetailDialog._();

  static Future<void> show({
    required BuildContext context,
    required CampusIncident incident,
    required UsacMapTheme theme,
    required Future<void> Function() onConfirm,
  }) {
    final remainingMinutes =
        incident.expiresAt.difference(DateTime.now()).inMinutes.clamp(1, 999);
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(theme.sheetBorderRadius),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(
          stripCampusParenthetical(incident.title),
          style: TextStyle(
            color: theme.textPrimaryColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              incident.type.label,
              style: TextStyle(color: theme.textSecondaryColor, fontSize: 13.0),
            ),
            if (incident.description != null &&
                incident.description!.isNotEmpty) ...[
              const SizedBox(height: 8.0),
              Text(
                stripCampusParenthetical(incident.description!),
                style: TextStyle(color: theme.textPrimaryColor),
              ),
            ],
            const SizedBox(height: 10.0),
            Text(
              '${incident.confirmationsCount} confirmaciones · ~$remainingMinutes min',
              style: TextStyle(color: theme.textSecondaryColor, fontSize: 12.0),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await onConfirm();
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
              }
            },
            child: const Text('Confirmar'),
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
