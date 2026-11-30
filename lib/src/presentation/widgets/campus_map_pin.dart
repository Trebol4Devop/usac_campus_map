import 'package:flutter/material.dart';
import '../themes/usac_map_theme.dart';

/// Devuelve un ícono consistente según la categoría del edificio o POI.
IconData campusCategoryIcon(String category) {
  switch (category.toLowerCase()) {
    case 'faculty':
      return Icons.school_rounded;
    case 'library':
    case 'bibliotecas':
      return Icons.local_library_rounded;
    case 'cafeterias':
      return Icons.local_cafe_rounded;
    case 'parking':
      return Icons.local_parking_rounded;
    case 'sanitarios':
      return Icons.wc_rounded;
    case 'cajeros':
      return Icons.atm_rounded;
    case 'garitas':
      return Icons.security_rounded;
    case 'admin':
    case 'oficinas':
      return Icons.account_balance_rounded;
    case 'laboratorios':
      return Icons.science_rounded;
    case 'aulas':
    case 'auditorios':
      return Icons.meeting_room_rounded;
    case 'sports':
      return Icons.sports_soccer_rounded;
    case 'green_area':
    case 'garden':
    case 'park':
      return Icons.park_rounded;
    case 'cultural':
    case 'monumentos':
      return Icons.museum_rounded;
    default:
      return Icons.place_rounded;
  }
}

/// Pin interactivo del mapa.
/// - Inactivo: círculo blanco con ícono oscuro nítido y sombra suave.
/// - Seleccionado: pin en forma de gota en color de acento con animación de escala.
class CampusMapPin extends StatelessWidget {
  final IconData icon;
  final bool isSelected;
  final VoidCallback? onTap;
  final String? tooltip;
  final UsacMapTheme theme;

  const CampusMapPin({
    super.key,
    required this.icon,
    this.isSelected = false,
    this.onTap,
    this.tooltip,
    this.theme = const UsacMapTheme(),
  });

  @override
  Widget build(BuildContext context) {
    final pin = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 48.0,
        height: 54.0,
        child: Center(
          child: AnimatedScale(
            scale: isSelected ? 1.15 : 1.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            child: isSelected ? _buildSelectedTeardrop() : _buildInactiveCircle(),
          ),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(
        message: tooltip!,
        child: pin,
      );
    }
    return pin;
  }

  Widget _buildInactiveCircle() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 38.0,
      height: 38.0,
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: theme.textPrimaryColor.withValues(alpha: 0.08),
          width: 1.5,
        ),
        boxShadow: theme.floatingShadow,
      ),
      child: Icon(
        icon,
        size: 19.0,
        color: theme.textPrimaryColor,
      ),
    );
  }

  Widget _buildSelectedTeardrop() {
    return SizedBox(
      width: 44.0,
      height: 50.0,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          CustomPaint(
            size: const Size(40.0, 48.0),
            painter: _TeardropPinPainter(
              fillColor: theme.selectedPinColor,
              borderColor: Colors.white,
            ),
          ),
          Positioned(
            top: 9.0,
            child: Icon(
              icon,
              size: 20.0,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _TeardropPinPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;

  const _TeardropPinPainter({
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w * 0.46;
    final cx = w / 2;
    final cy = r + 1.5;

    final path = Path()
      ..moveTo(cx, h - 1.5)
      ..quadraticBezierTo(cx - r * 0.95, cy + r * 0.9, cx - r, cy)
      ..arcToPoint(
        Offset(cx + r, cy),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..quadraticBezierTo(cx + r * 0.95, cy + r * 0.9, cx, h - 1.5)
      ..close();

    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.35), 5.0, false);

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _TeardropPinPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor;
  }
}
