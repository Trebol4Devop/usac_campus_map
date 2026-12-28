import 'package:flutter/material.dart';

import '../themes/campus_ui_icons.dart';
import '../themes/usac_map_theme.dart';

/// Definición de una categoría de exploración en el campus.
class CampusCategoryItem {
  final String id;
  final String label;
  final IconData icon;
  final Set<String> matchedCategories;

  const CampusCategoryItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.matchedCategories,
  });

  bool matches(String category) {
    return matchedCategories.contains(category.toLowerCase());
  }
}

/// Categorías principales del campus central USAC.
const List<CampusCategoryItem> kDefaultCampusCategories = [
  CampusCategoryItem(
    id: 'faculties',
    label: 'Facultades',
    icon: CampusUiIcons.school,
    matchedCategories: {'faculty'},
  ),
  CampusCategoryItem(
    id: 'cafeterias',
    label: 'Cafeterías',
    icon: CampusUiIcons.cafes,
    matchedCategories: {'cafeterias'},
  ),
  CampusCategoryItem(
    id: 'libraries',
    label: 'Bibliotecas',
    icon: CampusUiIcons.libraries,
    matchedCategories: {'library', 'bibliotecas'},
  ),
  CampusCategoryItem(
    id: 'parking',
    label: 'Parqueos',
    icon: CampusUiIcons.parking,
    matchedCategories: {'parking'},
  ),
  CampusCategoryItem(
    id: 'services',
    label: 'Servicios',
    icon: CampusUiIcons.allCategories,
    matchedCategories: {
      'service',
      'sanitarios',
      'cajeros',
      'admin',
      'oficinas',
      'garitas',
      'aulas',
      'laboratorios',
      'auditorios',
    },
  ),
];

/// Barra horizontal de chips de categoría fijada en la parte inferior del panel.
class CampusCategoryBar extends StatelessWidget {
  final List<CampusCategoryItem> categories;
  final CampusCategoryItem? selectedCategory;
  final ValueChanged<CampusCategoryItem?> onCategorySelected;
  final UsacMapTheme theme;
  final bool floating;

  const CampusCategoryBar({
    super.key,
    this.categories = kDefaultCampusCategories,
    required this.selectedCategory,
    required this.onCategorySelected,
    this.theme = const UsacMapTheme(),
    this.floating = false,
  });

  @override
  Widget build(BuildContext context) {
    final list = SizedBox(
      height: floating ? 34.0 : 40.0,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: floating ? 12.0 : 14.0),
        itemCount: categories.length,
        separatorBuilder: (_, __) => SizedBox(width: floating ? 6.0 : 8.0),
        itemBuilder: (context, index) {
          final item = categories[index];
          final isActive = selectedCategory?.id == item.id;
          return _CategoryChip(
            item: item,
            isActive: isActive,
            theme: theme,
            floating: floating,
            onTap: () => onCategorySelected(isActive ? null : item),
          );
        },
      ),
    );

    if (floating) {
      return list;
    }

    return Container(
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        border: Border(
          top: BorderSide(color: theme.borderColor),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: list,
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final CampusCategoryItem item;
  final bool isActive;
  final UsacMapTheme theme;
  final bool floating;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.item,
    required this.isActive,
    required this.theme,
    this.floating = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isActive
        ? theme.chipActiveColor
        : (floating ? theme.surfaceColor : theme.chipInactiveColor);
    final fgColor =
        isActive ? theme.onChipActiveColor : theme.textPrimaryColor;
    final radius = floating ? 20.0 : theme.controlBorderRadius;

    return Material(
      color: bgColor,
      elevation: floating ? 2.0 : 0.0,
      shadowColor: floating ? Colors.black26 : Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: BoxConstraints(minHeight: floating ? 34.0 : 38.0),
          padding: EdgeInsets.symmetric(
            horizontal: floating ? 10.0 : 12.0,
            vertical: floating ? 6.0 : 8.0,
          ),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(item.icon, size: 16.0, color: fgColor),
              const SizedBox(width: 6.0),
              Text(
                item.label,
                style: theme.chipTextStyle.copyWith(color: fgColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
