import 'package:flutter/material.dart';

import '../themes/usac_map_theme.dart';

class FloorSelector extends StatelessWidget {
  final int floorsCount;
  final int selectedFloor;
  final ValueChanged<int> onFloorSelected;
  final UsacMapTheme theme;

  const FloorSelector({
    super.key,
    required this.floorsCount,
    required this.selectedFloor,
    required this.onFloorSelected,
    this.theme = const UsacMapTheme(),
  });

  @override
  Widget build(BuildContext context) {
    if (floorsCount <= 1) {
      return const SizedBox.shrink();
    }

    final levels = List<int>.generate(floorsCount, (i) => floorsCount - i);
    final radius = theme.controlBorderRadius;

    return Material(
      color: theme.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: theme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 4.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: levels.map((level) {
            final isSelected = level == selectedFloor;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.0),
              child: InkWell(
                onTap: () => onFloorSelected(level),
                borderRadius: BorderRadius.circular(4.0),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 34.0,
                  height: 34.0,
                  decoration: BoxDecoration(
                    color: isSelected ? theme.primaryColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(4.0),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$level',
                    style: TextStyle(
                      color: isSelected
                          ? theme.onPrimaryColor
                          : theme.textPrimaryColor,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
