import 'package:flutter/material.dart';

import '../../../engine/search_engine.dart';
import '../../themes/campus_ui_icons.dart';
import '../../themes/usac_map_theme.dart';
import 'campus_responsive.dart';

/// Lista reutilizable de resultados de búsqueda en el campus.
class CampusSearchResultsList extends StatelessWidget {
  final List<SearchResult> results;
  final UsacMapTheme theme;
  final ValueChanged<SearchResult> onResultSelected;
  final double maxHeight;

  const CampusSearchResultsList({
    super.key,
    required this.results,
    required this.theme,
    required this.onResultSelected,
    this.maxHeight = 250.0,
  });

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) {
      return const SizedBox.shrink();
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Material(
        color: theme.surfaceColor,
        shape: Border(
          bottom: BorderSide(color: theme.borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 4.0),
          itemCount: results.length,
          separatorBuilder: (_, __) => const SizedBox(height: 2.0),
          itemBuilder: (context, index) {
            final r = results[index];
            final subtitle = stripCampusParenthetical(r.subtitle);
            return ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(theme.controlBorderRadius),
              ),
              leading: Icon(
                CampusUiIcons.categoryIcon(r.category),
                size: 18.0,
                color: theme.textSecondaryColor,
              ),
              title: Text(
                stripCampusParenthetical(r.title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.cardTitleTextStyle,
              ),
              subtitle: subtitle.isEmpty
                  ? null
                  : Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.subtitleTextStyle,
                    ),
              onTap: () => onResultSelected(r),
            );
          },
        ),
      ),
    );
  }
}

/// Barra superior acoplada al borde con campo de búsqueda directo, botón solo
/// ícono de modo claro/oscuro y acceso consolidado a configuración.
class CampusSearchOverlay extends StatelessWidget {
  final bool isExpanded;
  final bool hasSelectionOrFilter;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final List<SearchResult> results;
  final UsacMapTheme theme;
  final VoidCallback onExpandSearch;
  final VoidCallback onClearSelectionAndFilters;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onCloseSearch;
  final ValueChanged<SearchResult> onResultSelected;
  final VoidCallback? onOpenSettingsTap;
  final VoidCallback? onToggleDarkMode;
  final bool isSettingsHighlighted;
  final bool showResultsInline;
  final bool floating;
  final bool useTopSafeArea;

  const CampusSearchOverlay({
    super.key,
    required this.isExpanded,
    required this.hasSelectionOrFilter,
    required this.searchController,
    required this.searchFocusNode,
    required this.results,
    required this.theme,
    required this.onExpandSearch,
    required this.onClearSelectionAndFilters,
    required this.onQueryChanged,
    required this.onCloseSearch,
    required this.onResultSelected,
    this.onOpenSettingsTap,
    this.onToggleDarkMode,
    this.isSettingsHighlighted = false,
    this.showResultsInline = true,
    this.floating = false,
    this.useTopSafeArea = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = floating ? 24.0 : theme.controlBorderRadius;
    final hasQuery = searchController.text.trim().isNotEmpty;

    final searchField = Container(
      height: floating ? 44.0 : 40.0,
      decoration: BoxDecoration(
        color: floating ? theme.surfaceColor : theme.surfaceMutedColor,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: floating
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 10.0,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Tooltip(
            message: 'Buscar',
            child: InkWell(
              onTap: onExpandSearch,
              borderRadius: BorderRadius.circular(radius),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: floating ? 14.0 : 10.0,
                  vertical: 10.0,
                ),
                child: Icon(
                  CampusUiIcons.search,
                  size: 18.0,
                  color: theme.textSecondaryColor,
                ),
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: searchController,
              focusNode: searchFocusNode,
              textInputAction: TextInputAction.search,
              style: TextStyle(
                fontSize: 13.5,
                color: theme.textPrimaryColor,
              ),
              onTap: onExpandSearch,
              onChanged: onQueryChanged,
              decoration: InputDecoration(
                hintText: 'Buscar...',
                hintStyle: theme.subtitleTextStyle.copyWith(fontSize: 13.5),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          if (hasQuery)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Cerrar',
              icon: Icon(
                CampusUiIcons.close,
                size: 17.0,
                color: theme.textSecondaryColor,
              ),
              onPressed: onCloseSearch,
            )
          else if (hasSelectionOrFilter)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Limpiar',
              icon: Icon(
                CampusUiIcons.close,
                size: 17.0,
                color: theme.textSecondaryColor,
              ),
              onPressed: onClearSelectionAndFilters,
            ),
          if (floating && onToggleDarkMode != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onToggleDarkMode,
              icon: Icon(
                theme.isDark ? CampusUiIcons.sun : CampusUiIcons.moon,
                size: 18.0,
                color: theme.textPrimaryColor,
              ),
            ),
          if (floating && onOpenSettingsTap != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Configuración',
              onPressed: onOpenSettingsTap,
              icon: Icon(
                CampusUiIcons.sliders,
                size: 18.0,
                color: isSettingsHighlighted
                    ? theme.primaryColor
                    : theme.textPrimaryColor,
              ),
            ),
          if (floating) const SizedBox(width: 4.0),
        ],
      ),
    );

    if (floating) {
      final content = Padding(
        padding: const EdgeInsets.fromLTRB(12.0, 10.0, 12.0, 0.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            searchField,
            if (showResultsInline && results.isNotEmpty) ...[
              const SizedBox(height: 6.0),
              ClipRRect(
                borderRadius: BorderRadius.circular(14.0),
                child: CampusSearchResultsList(
                  results: results,
                  theme: theme,
                  onResultSelected: onResultSelected,
                ),
              ),
            ],
          ],
        ),
      );
      return useTopSafeArea ? SafeArea(bottom: false, child: content) : content;
    }

    final bar = Container(
      padding: const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 8.0),
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        border: Border(
          bottom: BorderSide(color: theme.borderColor),
        ),
      ),
      child: Row(
        children: [
          Expanded(child: searchField),
          if (onToggleDarkMode != null) ...[
            const SizedBox(width: 4.0),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onToggleDarkMode,
              icon: Icon(
                theme.isDark ? CampusUiIcons.sun : CampusUiIcons.moon,
                size: 19.0,
                color: theme.textPrimaryColor,
              ),
            ),
          ],
          if (onOpenSettingsTap != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Configuración',
              onPressed: onOpenSettingsTap,
              icon: Icon(
                CampusUiIcons.sliders,
                size: 19.0,
                color: isSettingsHighlighted
                    ? theme.primaryColor
                    : theme.textPrimaryColor,
              ),
            ),
        ],
      ),
    );

    return Material(
      color: theme.surfaceColor,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          useTopSafeArea ? SafeArea(bottom: false, child: bar) : bar,
          if (showResultsInline && results.isNotEmpty)
            CampusSearchResultsList(
              results: results,
              theme: theme,
              onResultSelected: onResultSelected,
            ),
        ],
      ),
    );
  }
}
