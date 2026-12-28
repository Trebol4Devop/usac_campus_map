import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide NavigationMode;
import 'package:usac_campus_map/usac_campus_map.dart';

void main() {
  runApp(const UsacCampusMapExampleApp());
}

class DemoUiState extends ChangeNotifier {
  bool isDarkMode = false;
  bool useVectorTiles = !kIsWeb;

  UsacMapPalette get activePalette =>
      isDarkMode ? UsacMapPalette.zanateDark : UsacMapPalette.zanateLight;

  void toggleDarkMode(bool value) {
    if (isDarkMode != value) {
      isDarkMode = value;
      notifyListeners();
    }
  }

  void setUseVectorTiles(bool value) {
    if (useVectorTiles != value) {
      useVectorTiles = value;
      notifyListeners();
    }
  }
}

class UsacCampusMapExampleApp extends StatefulWidget {
  const UsacCampusMapExampleApp({super.key});

  @override
  State<UsacCampusMapExampleApp> createState() =>
      _UsacCampusMapExampleAppState();
}

class _UsacCampusMapExampleAppState extends State<UsacCampusMapExampleApp> {
  final DemoUiState _uiState = DemoUiState();

  @override
  void dispose() {
    _uiState.dispose();
    super.dispose();
  }

  ThemeData _buildAppTheme(UsacMapPalette palette) {
    return ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: palette.primary,
        brightness: palette.brightness,
        primary: palette.primary,
        onPrimary: palette.onPrimary,
        secondary: palette.accent,
        onSecondary: palette.onAccent,
        surface: palette.surface,
        onSurface: palette.textPrimary,
        outline: palette.border,
      ),
      scaffoldBackgroundColor: palette.surface,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _uiState,
      builder: (context, _) {
        final palette = _uiState.activePalette;
        return MaterialApp(
          title: 'Mapa Campus USAC',
          debugShowCheckedModeBanner: false,
          themeMode: _uiState.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          theme: _buildAppTheme(UsacMapPalette.zanateLight),
          darkTheme: _buildAppTheme(UsacMapPalette.zanateDark),
          home: CampusMapHomePage(
            uiState: _uiState,
            palette: palette,
          ),
        );
      },
    );
  }
}

class CampusMapHomePage extends StatefulWidget {
  final DemoUiState uiState;
  final UsacMapPalette palette;

  const CampusMapHomePage({
    super.key,
    required this.uiState,
    required this.palette,
  });

  @override
  State<CampusMapHomePage> createState() => _CampusMapHomePageState();
}

class _CampusMapHomePageState extends State<CampusMapHomePage> {
  late final UsacCampusMapController _mapController;

  // Para desarrollo usa OSM + Esri público con allowBulkPrecache: false y
  // OpenFreeMap para la capa vectorial. Antes de publicar en producción
  // comercial, configura un proveedor autorizado (.mapTiler, .mapbox, etc.).
  CampusTileSourcesConfig _buildTileSources(bool useVectorTiles) {
    return CampusTileSourcesConfig.developmentDefaults(
      userAgentPackageName: 'gt.edu.usac.campus_map.example',
      vectorConfig: useVectorTiles ? CampusVectorTileConfig.openFreeMap() : null,
    );
  }

  @override
  void initState() {
    super.initState();
    _mapController = UsacCampusMapController(
      tileSources: _buildTileSources(widget.uiState.useVectorTiles),
    );
    _mapController.loadData();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _showFeedback(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _onVectorToggleChanged(bool enabled) async {
    widget.uiState.setUseVectorTiles(enabled);
    _mapController.setTileSources(_buildTileSources(enabled));
    _mapController.setMapLayer(CampusMapLayerType.streets);
    _showFeedback(enabled ? 'Calles · Vectorial' : 'Calles · Raster');
  }

  Widget _buildSettingsExtra(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.uiState,
      builder: (context, _) {
        final palette = widget.uiState.activePalette;
        final mapTheme = UsacMapTheme.fromPalette(
          palette,
          tileSources: _buildTileSources(widget.uiState.useVectorTiles),
        );

        return Row(
          children: [
            Icon(
              CampusUiIcons.streets,
              size: 17.0,
              color: mapTheme.textSecondaryColor,
            ),
            const SizedBox(width: 10.0),
            Expanded(
              child: Text(
                'Vectorial',
                style: TextStyle(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w500,
                  color: mapTheme.textPrimaryColor,
                ),
              ),
            ),
            Switch.adaptive(
              value: widget.uiState.useVectorTiles,
              activeTrackColor: mapTheme.primaryColor,
              activeThumbColor: mapTheme.onPrimaryColor,
              onChanged: _onVectorToggleChanged,
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sources = _buildTileSources(widget.uiState.useVectorTiles);
    final mapTheme = UsacMapTheme.fromPalette(
      widget.palette,
      tileSources: sources,
    );

    return Scaffold(
      body: UsacCampusMap(
        controller: _mapController,
        theme: mapTheme,
        settingsExtraBuilder: kIsWeb ? null : _buildSettingsExtra,
        onAttributionTap: (url) {
          _showFeedback(url);
        },
      ),
    );
  }
}
