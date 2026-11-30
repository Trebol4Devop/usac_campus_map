import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../models/campus_tile_config.dart';

class UsacMapTheme {
  final Color primaryColor;
  final Color accentColor;
  final Color selectedPinColor;
  final Color surfaceColor;
  final Color surfaceMutedColor;
  final Color textPrimaryColor;
  final Color textSecondaryColor;
  final Color chipActiveColor;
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
    this.primaryColor = const Color(0xFF002B49),
    this.accentColor = const Color(0xFFD4AF37),
    this.selectedPinColor = const Color(0xFF005BAC),
    this.surfaceColor = Colors.white,
    this.surfaceMutedColor = const Color(0xFFF3F4F6),
    this.textPrimaryColor = const Color(0xFF111827),
    this.textSecondaryColor = const Color(0xFF6B7280),
    this.chipActiveColor = const Color(0xFF181A1F),
    this.chipInactiveColor = const Color(0xFFF3F4F6),
    this.buildingDefaultColor = const Color(0x35002B49),
    this.buildingBorderColor = const Color(0xFF002B49),
    this.buildingSelectedColor = const Color(0x80D4AF37),
    this.buildingSelectedBorderColor = const Color(0xFFB8860B),
    this.routeStandardColor = const Color(0xFF005BAC),
    this.routeStairsColor = const Color(0xFFE65100),
    this.routeCoveredColor = const Color(0xFF2E7D32),
    this.routeWidth = 5.0,
    this.userLocationColor = const Color(0xFF0288D1),
    this.boundaryFillColor = const Color(0x15002B49),
    this.boundaryBorderColor = const Color(0x40002B49),
    this.controlBorderRadius = 14.0,
    this.sheetBorderRadius = 24.0,
    this.tileUrlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    this.userAgentPackageName = 'gt.edu.usac.campus_map',
    this.offlineOnly = false,
    this.tileProvider,
    this.tileSources,
  });

  List<BoxShadow> get floatingShadow => const [
        BoxShadow(
          color: Color(0x1A000000),
          blurRadius: 12.0,
          offset: Offset(0, 4),
        ),
        BoxShadow(
          color: Color(0x0D000000),
          blurRadius: 3.0,
          offset: Offset(0, 1),
        ),
      ];

  List<BoxShadow> get cardShadow => const [
        BoxShadow(
          color: Color(0x12000000),
          blurRadius: 10.0,
          offset: Offset(0, 3),
        ),
      ];

  TextStyle get titleTextStyle => TextStyle(
        fontSize: 17.0,
        fontWeight: FontWeight.w700,
        color: textPrimaryColor,
        letterSpacing: -0.2,
      );

  TextStyle get cardTitleTextStyle => TextStyle(
        fontSize: 14.0,
        fontWeight: FontWeight.w700,
        color: textPrimaryColor,
        height: 1.2,
      );

  TextStyle get subtitleTextStyle => TextStyle(
        fontSize: 12.0,
        fontWeight: FontWeight.w500,
        color: textSecondaryColor,
      );

  TextStyle get chipTextStyle => const TextStyle(
        fontSize: 13.0,
        fontWeight: FontWeight.w600,
      );

  UsacMapTheme copyWith({
    Color? primaryColor,
    Color? accentColor,
    Color? selectedPinColor,
    Color? surfaceColor,
    Color? surfaceMutedColor,
    Color? textPrimaryColor,
    Color? textSecondaryColor,
    Color? chipActiveColor,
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
      primaryColor: primaryColor ?? this.primaryColor,
      accentColor: accentColor ?? this.accentColor,
      selectedPinColor: selectedPinColor ?? this.selectedPinColor,
      surfaceColor: surfaceColor ?? this.surfaceColor,
      surfaceMutedColor: surfaceMutedColor ?? this.surfaceMutedColor,
      textPrimaryColor: textPrimaryColor ?? this.textPrimaryColor,
      textSecondaryColor: textSecondaryColor ?? this.textSecondaryColor,
      chipActiveColor: chipActiveColor ?? this.chipActiveColor,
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
}
