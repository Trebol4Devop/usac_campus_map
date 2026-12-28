import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../models/campus_tile_config.dart';

/// Paleta de colores modular e intercambiable para `UsacMapTheme`, basada en
/// el sistema visual oficial de Zanate en variantes clara y oscura.
@immutable
class UsacMapPalette {
  final String id;
  final String name;
  final Brightness brightness;
  final Color primary;
  final Color onPrimary;
  final Color accent;
  final Color onAccent;
  final Color selectedPin;
  final Color surface;
  final Color surfaceMuted;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color chipActive;
  final Color onChipActive;
  final Color chipInactive;
  final Color buildingDefault;
  final Color buildingBorder;
  final Color buildingSelected;
  final Color buildingSelectedBorder;
  final Color routeStandard;
  final Color routeStairs;
  final Color routeCovered;
  final Color userLocation;
  final Color boundaryFill;
  final Color boundaryBorder;

  const UsacMapPalette({
    required this.id,
    required this.name,
    required this.brightness,
    required this.primary,
    required this.onPrimary,
    required this.accent,
    required this.onAccent,
    required this.selectedPin,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.chipActive,
    required this.onChipActive,
    required this.chipInactive,
    required this.buildingDefault,
    required this.buildingBorder,
    required this.buildingSelected,
    required this.buildingSelectedBorder,
    required this.routeStandard,
    required this.routeStairs,
    required this.routeCovered,
    required this.userLocation,
    required this.boundaryFill,
    required this.boundaryBorder,
  });

  /// Paleta clara oficial inspirada en el ecosistema Zanate.
  static const UsacMapPalette zanateLight = UsacMapPalette(
    id: 'zanate_light',
    name: 'Zanate Claro',
    brightness: Brightness.light,
    primary: Color(0xFF0B0D10),
    onPrimary: Colors.white,
    accent: Color(0xFFF5C518),
    onAccent: Color(0xFF0B0D10),
    selectedPin: Color(0xFF004B87),
    surface: Colors.white,
    surfaceMuted: Color(0xFFF8FAFC),
    border: Color(0xFFE2E8F0),
    textPrimary: Color(0xFF0B0D10),
    textSecondary: Color(0xFF64748B),
    chipActive: Color(0xFF0B0D10),
    onChipActive: Colors.white,
    chipInactive: Color(0xFFF1F5F9),
    buildingDefault: Color(0x280B0D10),
    buildingBorder: Color(0xFF0B0D10),
    buildingSelected: Color(0x99F5C518),
    buildingSelectedBorder: Color(0xFF0B0D10),
    routeStandard: Color(0xFF0284C7),
    routeStairs: Color(0xFFEA580C),
    routeCovered: Color(0xFF16A34A),
    userLocation: Color(0xFF0284C7),
    boundaryFill: Color(0x10F5C518),
    boundaryBorder: Color(0x350B0D10),
  );

  /// Paleta oscura oficial inspirada en el ecosistema Zanate.
  static const UsacMapPalette zanateDark = UsacMapPalette(
    id: 'zanate_dark',
    name: 'Zanate Oscuro',
    brightness: Brightness.dark,
    primary: Color(0xFFF5C518),
    onPrimary: Color(0xFF0B0D10),
    accent: Color(0xFFF5C518),
    onAccent: Color(0xFF0B0D10),
    selectedPin: Color(0xFFF5C518),
    surface: Color(0xFF14181F),
    surfaceMuted: Color(0xFF1C212B),
    border: Color(0xFF28303D),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    chipActive: Color(0xFFF5C518),
    onChipActive: Color(0xFF0B0D10),
    chipInactive: Color(0xFF1C212B),
    buildingDefault: Color(0x5514181F),
    buildingBorder: Color(0xFF64748B),
    buildingSelected: Color(0x99F5C518),
    buildingSelectedBorder: Color(0xFFF5C518),
    routeStandard: Color(0xFF38BDF8),
    routeStairs: Color(0xFFFB923C),
    routeCovered: Color(0xFF4ADE80),
    userLocation: Color(0xFF38BDF8),
    boundaryFill: Color(0x10F5C518),
    boundaryBorder: Color(0x40F5C518),
  );

  static const List<UsacMapPalette> presets = [
    zanateLight,
    zanateDark,
  ];

  UsacMapTheme toTheme({
    CampusTileSourcesConfig? tileSources,
    TileProvider? tileProvider,
    bool offlineOnly = false,
    double controlBorderRadius = 12.0,
    double sheetBorderRadius = 16.0,
    double routeWidth = 5.0,
    String tileUrlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    String userAgentPackageName = 'gt.edu.usac.campus_map',
  }) {
    return UsacMapTheme.fromPalette(
      this,
      tileSources: tileSources,
      tileProvider: tileProvider,
      offlineOnly: offlineOnly,
      controlBorderRadius: controlBorderRadius,
      sheetBorderRadius: sheetBorderRadius,
      routeWidth: routeWidth,
      tileUrlTemplate: tileUrlTemplate,
      userAgentPackageName: userAgentPackageName,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UsacMapPalette &&
        other.id == id &&
        other.name == name &&
        other.brightness == brightness &&
        other.primary == primary &&
        other.onPrimary == onPrimary &&
        other.accent == accent &&
        other.onAccent == onAccent &&
        other.selectedPin == selectedPin &&
        other.surface == surface &&
        other.surfaceMuted == surfaceMuted &&
        other.border == border &&
        other.textPrimary == textPrimary &&
        other.textSecondary == textSecondary &&
        other.chipActive == chipActive &&
        other.onChipActive == onChipActive &&
        other.chipInactive == chipInactive &&
        other.buildingDefault == buildingDefault &&
        other.buildingBorder == buildingBorder &&
        other.buildingSelected == buildingSelected &&
        other.buildingSelectedBorder == buildingSelectedBorder &&
        other.routeStandard == routeStandard &&
        other.routeStairs == routeStairs &&
        other.routeCovered == routeCovered &&
        other.userLocation == userLocation &&
        other.boundaryFill == boundaryFill &&
        other.boundaryBorder == boundaryBorder;
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        name,
        brightness,
        primary,
        onPrimary,
        accent,
        onAccent,
        selectedPin,
        surface,
        surfaceMuted,
        border,
        textPrimary,
        textSecondary,
        chipActive,
        onChipActive,
        chipInactive,
        buildingDefault,
        buildingBorder,
        buildingSelected,
        buildingSelectedBorder,
        routeStandard,
        routeStairs,
        routeCovered,
        userLocation,
        boundaryFill,
        boundaryBorder,
      ]);
}

class UsacMapTheme {
  final Brightness brightness;
  final Color primaryColor;
  final Color onPrimaryColor;
  final Color accentColor;
  final Color selectedPinColor;
  final Color surfaceColor;
  final Color surfaceMutedColor;
  final Color borderColor;
  final Color textPrimaryColor;
  final Color textSecondaryColor;
  final Color chipActiveColor;
  final Color onChipActiveColor;
  final Color chipInactiveColor;
  final Color buildingDefaultColor;
  final Color buildingBorderColor;
  final Color buildingSelectedColor;
  final Color buildingSelectedBorderColor;
  final Color routeStandardColor;
  final Color routeStairsColor;
  final Color routeCoveredColor;
  final double routeWidth;
  final Color userLocationColor;
  final Color boundaryFillColor;
  final Color boundaryBorderColor;
  final double controlBorderRadius;
  final double sheetBorderRadius;
  final String tileUrlTemplate;
  final String userAgentPackageName;
  final bool offlineOnly;
  final TileProvider? tileProvider;
  final CampusTileSourcesConfig? tileSources;

  const UsacMapTheme({
    this.brightness = Brightness.light,
    this.primaryColor = const Color(0xFF0B0D10),
    this.onPrimaryColor = Colors.white,
    this.accentColor = const Color(0xFFF5C518),
    this.selectedPinColor = const Color(0xFF004B87),
    this.surfaceColor = Colors.white,
    this.surfaceMutedColor = const Color(0xFFF8FAFC),
    this.borderColor = const Color(0xFFE2E8F0),
    this.textPrimaryColor = const Color(0xFF0B0D10),
    this.textSecondaryColor = const Color(0xFF64748B),
    this.chipActiveColor = const Color(0xFF0B0D10),
    this.onChipActiveColor = Colors.white,
    this.chipInactiveColor = const Color(0xFFF1F5F9),
    this.buildingDefaultColor = const Color(0x280B0D10),
    this.buildingBorderColor = const Color(0xFF0B0D10),
    this.buildingSelectedColor = const Color(0x99F5C518),
    this.buildingSelectedBorderColor = const Color(0xFF0B0D10),
    this.routeStandardColor = const Color(0xFF0284C7),
    this.routeStairsColor = const Color(0xFFEA580C),
    this.routeCoveredColor = const Color(0xFF16A34A),
    this.routeWidth = 5.0,
    this.userLocationColor = const Color(0xFF0284C7),
    this.boundaryFillColor = const Color(0x10F5C518),
    this.boundaryBorderColor = const Color(0x350B0D10),
    this.controlBorderRadius = 12.0,
    this.sheetBorderRadius = 16.0,
    this.tileUrlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    this.userAgentPackageName = 'gt.edu.usac.campus_map',
    this.offlineOnly = false,
    this.tileProvider,
    this.tileSources,
  });

  /// Paleta oscura oficial Zanate de alto contraste para visualización nocturna.
  const UsacMapTheme.dark({
    this.brightness = Brightness.dark,
    this.primaryColor = const Color(0xFFF5C518),
    this.onPrimaryColor = const Color(0xFF0B0D10),
    this.accentColor = const Color(0xFFF5C518),
    this.selectedPinColor = const Color(0xFFF5C518),
    this.surfaceColor = const Color(0xFF14181F),
    this.surfaceMutedColor = const Color(0xFF1C212B),
    this.borderColor = const Color(0xFF28303D),
    this.textPrimaryColor = const Color(0xFFF8FAFC),
    this.textSecondaryColor = const Color(0xFF94A3B8),
    this.chipActiveColor = const Color(0xFFF5C518),
    this.onChipActiveColor = const Color(0xFF0B0D10),
    this.chipInactiveColor = const Color(0xFF1C212B),
    this.buildingDefaultColor = const Color(0x5514181F),
    this.buildingBorderColor = const Color(0xFF64748B),
    this.buildingSelectedColor = const Color(0x99F5C518),
    this.buildingSelectedBorderColor = const Color(0xFFF5C518),
    this.routeStandardColor = const Color(0xFF38BDF8),
    this.routeStairsColor = const Color(0xFFFB923C),
    this.routeCoveredColor = const Color(0xFF4ADE80),
    this.routeWidth = 5.0,
    this.userLocationColor = const Color(0xFF38BDF8),
    this.boundaryFillColor = const Color(0x10F5C518),
    this.boundaryBorderColor = const Color(0x40F5C518),
    this.controlBorderRadius = 12.0,
    this.sheetBorderRadius = 16.0,
    this.tileUrlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    this.userAgentPackageName = 'gt.edu.usac.campus_map',
    this.offlineOnly = false,
    this.tileProvider,
    this.tileSources,
  });

  /// Construye un tema completo y contrastado a partir de cualquier [UsacMapPalette].
  factory UsacMapTheme.fromPalette(
    UsacMapPalette palette, {
    CampusTileSourcesConfig? tileSources,
    TileProvider? tileProvider,
    bool offlineOnly = false,
    double controlBorderRadius = 12.0,
    double sheetBorderRadius = 16.0,
    double routeWidth = 5.0,
    String tileUrlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    String userAgentPackageName = 'gt.edu.usac.campus_map',
  }) {
    return UsacMapTheme(
      brightness: palette.brightness,
      primaryColor: palette.primary,
      onPrimaryColor: palette.onPrimary,
      accentColor: palette.accent,
      selectedPinColor: palette.selectedPin,
      surfaceColor: palette.surface,
      surfaceMutedColor: palette.surfaceMuted,
      borderColor: palette.border,
      textPrimaryColor: palette.textPrimary,
      textSecondaryColor: palette.textSecondary,
      chipActiveColor: palette.chipActive,
      onChipActiveColor: palette.onChipActive,
      chipInactiveColor: palette.chipInactive,
      buildingDefaultColor: palette.buildingDefault,
      buildingBorderColor: palette.buildingBorder,
      buildingSelectedColor: palette.buildingSelected,
      buildingSelectedBorderColor: palette.buildingSelectedBorder,
      routeStandardColor: palette.routeStandard,
      routeStairsColor: palette.routeStairs,
      routeCoveredColor: palette.routeCovered,
      routeWidth: routeWidth,
      userLocationColor: palette.userLocation,
      boundaryFillColor: palette.boundaryFill,
      boundaryBorderColor: palette.boundaryBorder,
      controlBorderRadius: controlBorderRadius,
      sheetBorderRadius: sheetBorderRadius,
      tileUrlTemplate: tileUrlTemplate,
      userAgentPackageName: userAgentPackageName,
      offlineOnly: offlineOnly,
      tileProvider: tileProvider,
      tileSources: tileSources,
    );
  }

  /// Selecciona automáticamente el tema claro u oscuro según [brightness].
  factory UsacMapTheme.fromBrightness(Brightness brightness) {
    return brightness == Brightness.dark
        ? const UsacMapTheme.dark()
        : const UsacMapTheme();
  }

  /// Adapta automáticamente el tema del mapa al [ThemeData] de la app anfitriona.
  factory UsacMapTheme.fromThemeData(
    ThemeData themeData, {
    CampusTileSourcesConfig? tileSources,
    TileProvider? tileProvider,
    bool offlineOnly = false,
  }) {
    final base = themeData.brightness == Brightness.dark
        ? const UsacMapTheme.dark()
        : const UsacMapTheme();
    final cs = themeData.colorScheme;
    return base.copyWith(
      brightness: themeData.brightness,
      primaryColor: cs.primary,
      onPrimaryColor: cs.onPrimary,
      accentColor: cs.secondary,
      surfaceColor: cs.surface,
      surfaceMutedColor: cs.surfaceContainerHighest,
      borderColor: cs.outlineVariant,
      textPrimaryColor: cs.onSurface,
      textSecondaryColor: cs.onSurfaceVariant,
      chipActiveColor: cs.primary,
      onChipActiveColor: cs.onPrimary,
      tileSources: tileSources,
      tileProvider: tileProvider,
      offlineOnly: offlineOnly,
    );
  }

  bool get isDark => brightness == Brightness.dark;

  List<BoxShadow> get floatingShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x45000000),
            blurRadius: 8.0,
            offset: Offset(0, 2),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x140F172A),
            blurRadius: 8.0,
            offset: Offset(0, 2),
          ),
        ];

  List<BoxShadow> get cardShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 6.0,
            offset: Offset(0, 2),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x0D0F172A),
            blurRadius: 6.0,
            offset: Offset(0, 2),
          ),
        ];

  TextStyle get titleTextStyle => TextStyle(
        fontSize: 15.0,
        fontWeight: FontWeight.w700,
        color: textPrimaryColor,
        letterSpacing: -0.2,
      );

  TextStyle get cardTitleTextStyle => TextStyle(
        fontSize: 13.0,
        fontWeight: FontWeight.w600,
        color: textPrimaryColor,
        height: 1.2,
      );

  TextStyle get subtitleTextStyle => TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        color: textSecondaryColor,
      );

  TextStyle get chipTextStyle => const TextStyle(
        fontSize: 12.0,
        fontWeight: FontWeight.w600,
      );

  UsacMapTheme copyWith({
    Brightness? brightness,
    Color? primaryColor,
    Color? onPrimaryColor,
    Color? accentColor,
    Color? selectedPinColor,
    Color? surfaceColor,
    Color? surfaceMutedColor,
    Color? borderColor,
    Color? textPrimaryColor,
    Color? textSecondaryColor,
    Color? chipActiveColor,
    Color? onChipActiveColor,
    Color? chipInactiveColor,
    Color? buildingDefaultColor,
    Color? buildingBorderColor,
    Color? buildingSelectedColor,
    Color? buildingSelectedBorderColor,
    Color? routeStandardColor,
    Color? routeStairsColor,
    Color? routeCoveredColor,
    double? routeWidth,
    Color? userLocationColor,
    Color? boundaryFillColor,
    Color? boundaryBorderColor,
    double? controlBorderRadius,
    double? sheetBorderRadius,
    String? tileUrlTemplate,
    String? userAgentPackageName,
    bool? offlineOnly,
    TileProvider? tileProvider,
    CampusTileSourcesConfig? tileSources,
  }) {
    return UsacMapTheme(
      brightness: brightness ?? this.brightness,
      primaryColor: primaryColor ?? this.primaryColor,
      onPrimaryColor: onPrimaryColor ?? this.onPrimaryColor,
      accentColor: accentColor ?? this.accentColor,
      selectedPinColor: selectedPinColor ?? this.selectedPinColor,
      surfaceColor: surfaceColor ?? this.surfaceColor,
      surfaceMutedColor: surfaceMutedColor ?? this.surfaceMutedColor,
      borderColor: borderColor ?? this.borderColor,
      textPrimaryColor: textPrimaryColor ?? this.textPrimaryColor,
      textSecondaryColor: textSecondaryColor ?? this.textSecondaryColor,
      chipActiveColor: chipActiveColor ?? this.chipActiveColor,
      onChipActiveColor: onChipActiveColor ?? this.onChipActiveColor,
      chipInactiveColor: chipInactiveColor ?? this.chipInactiveColor,
      buildingDefaultColor: buildingDefaultColor ?? this.buildingDefaultColor,
      buildingBorderColor: buildingBorderColor ?? this.buildingBorderColor,
      buildingSelectedColor:
          buildingSelectedColor ?? this.buildingSelectedColor,
      buildingSelectedBorderColor:
          buildingSelectedBorderColor ?? this.buildingSelectedBorderColor,
      routeStandardColor: routeStandardColor ?? this.routeStandardColor,
      routeStairsColor: routeStairsColor ?? this.routeStairsColor,
      routeCoveredColor: routeCoveredColor ?? this.routeCoveredColor,
      routeWidth: routeWidth ?? this.routeWidth,
      userLocationColor: userLocationColor ?? this.userLocationColor,
      boundaryFillColor: boundaryFillColor ?? this.boundaryFillColor,
      boundaryBorderColor: boundaryBorderColor ?? this.boundaryBorderColor,
      controlBorderRadius: controlBorderRadius ?? this.controlBorderRadius,
      sheetBorderRadius: sheetBorderRadius ?? this.sheetBorderRadius,
      tileUrlTemplate: tileUrlTemplate ?? this.tileUrlTemplate,
      userAgentPackageName: userAgentPackageName ?? this.userAgentPackageName,
      offlineOnly: offlineOnly ?? this.offlineOnly,
      tileProvider: tileProvider ?? this.tileProvider,
      tileSources: tileSources ?? this.tileSources,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UsacMapTheme &&
        other.brightness == brightness &&
        other.primaryColor == primaryColor &&
        other.onPrimaryColor == onPrimaryColor &&
        other.accentColor == accentColor &&
        other.selectedPinColor == selectedPinColor &&
        other.surfaceColor == surfaceColor &&
        other.surfaceMutedColor == surfaceMutedColor &&
        other.borderColor == borderColor &&
        other.textPrimaryColor == textPrimaryColor &&
        other.textSecondaryColor == textSecondaryColor &&
        other.chipActiveColor == chipActiveColor &&
        other.onChipActiveColor == onChipActiveColor &&
        other.chipInactiveColor == chipInactiveColor &&
        other.buildingDefaultColor == buildingDefaultColor &&
        other.buildingBorderColor == buildingBorderColor &&
        other.buildingSelectedColor == buildingSelectedColor &&
        other.buildingSelectedBorderColor == buildingSelectedBorderColor &&
        other.routeStandardColor == routeStandardColor &&
        other.routeStairsColor == routeStairsColor &&
        other.routeCoveredColor == routeCoveredColor &&
        other.routeWidth == routeWidth &&
        other.userLocationColor == userLocationColor &&
        other.boundaryFillColor == boundaryFillColor &&
        other.boundaryBorderColor == boundaryBorderColor &&
        other.controlBorderRadius == controlBorderRadius &&
        other.sheetBorderRadius == sheetBorderRadius &&
        other.tileUrlTemplate == tileUrlTemplate &&
        other.userAgentPackageName == userAgentPackageName &&
        other.offlineOnly == offlineOnly &&
        other.tileProvider == tileProvider &&
        other.tileSources == tileSources;
  }

  @override
  int get hashCode => Object.hashAll([
        brightness,
        primaryColor,
        onPrimaryColor,
        accentColor,
        selectedPinColor,
        surfaceColor,
        surfaceMutedColor,
        borderColor,
        textPrimaryColor,
        textSecondaryColor,
        chipActiveColor,
        onChipActiveColor,
        chipInactiveColor,
        buildingDefaultColor,
        buildingBorderColor,
        buildingSelectedColor,
        buildingSelectedBorderColor,
        routeStandardColor,
        routeStairsColor,
        routeCoveredColor,
        routeWidth,
        userLocationColor,
        boundaryFillColor,
        boundaryBorderColor,
        controlBorderRadius,
        sheetBorderRadius,
        tileUrlTemplate,
        userAgentPackageName,
        offlineOnly,
        tileProvider,
        tileSources,
      ]);
}
