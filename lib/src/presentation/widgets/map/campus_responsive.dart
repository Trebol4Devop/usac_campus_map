import 'package:flutter/material.dart';

import '../../themes/usac_map_theme.dart';

/// Elimina cualquier segmento entre paréntesis de un texto visible en interfaz
/// sin alterar los datos subyacentes usados para búsqueda o ruteo.
String stripCampusParenthetical(String text) {
  final cleaned = text
      .replaceAll(RegExp(r'\s*\([^)]*\)'), '')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();
  return cleaned.isEmpty ? text.trim() : cleaned;
}

/// Clases de tamaño de pantalla para adaptar la arquitectura entre móvil,
/// tableta y escritorio/PC.
enum CampusViewportClass {
  mobile,
  tablet,
  desktop,
}

/// Breakpoints de diseño responsivo:
/// - `< 640 px`: teléfono (barra superior acoplada + panel inferior compacto)
/// - `640..959 px`: tableta (panel lateral de 310 px + diálogos adaptativos)
/// - `>= 960 px`: escritorio/PC (panel lateral de 360 px + cajón de configuración)
CampusViewportClass campusViewportForWidth(double width) {
  if (width >= 960.0) return CampusViewportClass.desktop;
  if (width >= 640.0) return CampusViewportClass.tablet;
  return CampusViewportClass.mobile;
}

/// Presenta paneles modales secundarios de forma adaptativa:
/// - En tableta/PC: diálogo centrado limpio con bordes definidos (`borderColor`).
/// - En teléfono: hoja inferior nítida acoplada al borde inferior y segura para teclado.
Future<T?> showCampusAdaptivePanel<T>({
  required BuildContext context,
  required UsacMapTheme theme,
  required WidgetBuilder builder,
  double dialogMaxWidth = 460.0,
  double dialogMaxHeight = 620.0,
}) {
  final width = MediaQuery.sizeOf(context).width;
  if (width >= 640.0) {
    return showDialog<T>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0.0,
        insetPadding: const EdgeInsets.all(24.0),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: dialogMaxWidth,
            maxHeight: dialogMaxHeight,
          ),
          child: Material(
            color: theme.surfaceColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(theme.sheetBorderRadius),
              side: BorderSide(color: theme.borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: builder(ctx),
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: Material(
        color: theme.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(theme.sheetBorderRadius),
          ),
          side: BorderSide(color: theme.borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: builder(ctx),
      ),
    ),
  );
}
