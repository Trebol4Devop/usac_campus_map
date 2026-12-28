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
    enableDrag: true,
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

/// Barra superior arrastrable hacia abajo (táctil y mouse) con opción de botón `×`
/// para cerrar hojas y submenús inferiores de forma intuitiva.
class CampusSheetDragHandle extends StatefulWidget {
  final UsacMapTheme theme;
  final VoidCallback? onClose;
  final bool showCloseButton;

  const CampusSheetDragHandle({
    super.key,
    required this.theme,
    this.onClose,
    this.showCloseButton = false,
  });

  @override
  State<CampusSheetDragHandle> createState() => _CampusSheetDragHandleState();
}

class _CampusSheetDragHandleState extends State<CampusSheetDragHandle> {
  double _dragDistance = 0.0;
  bool _dismissed = false;

  void _triggerClose() {
    if (_dismissed || widget.onClose == null) return;
    _dismissed = true;
    widget.onClose!();
  }

  @override
  Widget build(BuildContext context) {
    final handle = Container(
      width: 36.0,
      height: 4.0,
      decoration: BoxDecoration(
        color: widget.theme.borderColor,
        borderRadius: BorderRadius.circular(2.0),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) {
        _dragDistance = 0.0;
        _dismissed = false;
      },
      onVerticalDragUpdate: (details) {
        if (details.delta.dy > 0) {
          _dragDistance += details.delta.dy;
          if (_dragDistance >= 28.0) {
            _triggerClose();
          }
        }
      },
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 100.0) {
          _triggerClose();
        }
        _dragDistance = 0.0;
      },
      child: widget.showCloseButton && widget.onClose != null
          ? SizedBox(
              height: 36.0,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  handle,
                  Positioned(
                    right: 6.0,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Cerrar',
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18.0,
                        color: widget.theme.textSecondaryColor,
                      ),
                      onPressed: widget.onClose,
                    ),
                  ),
                ],
              ),
            )
          : Padding(
              padding: const EdgeInsets.only(top: 10.0, bottom: 10.0),
              child: Center(child: handle),
            ),
    );
  }
}
