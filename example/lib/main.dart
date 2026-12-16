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
      onVoicePrompt: (prompt) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..removeCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Indicación: $prompt'),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
      },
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

  void _onVectorToggleChanged(bool enabled) {
    widget.uiState.setUseVectorTiles(enabled);
    _mapController.setTileSources(_buildTileSources(enabled));
    _mapController.setMapLayer(CampusMapLayerType.streets);
    _showFeedback(enabled ? 'Calles · Vectorial' : 'Calles · Raster');
  }

  Future<void> _openRoutePlanner(UsacMapTheme mapTheme) async {
    final buildings = _mapController.buildings;
    if (buildings.length < 2) {
      _showFeedback('Cargando...');
      return;
    }

    CampusBuilding selectedOrigin = buildings.firstWhere(
      (b) => b.id == 't-3',
      orElse: () => buildings.first,
    );
    CampusBuilding selectedDest = _mapController.selectedBuilding ??
        buildings.firstWhere(
          (b) => b.id == 't-1',
          orElse: () => buildings[1],
        );
    if (selectedOrigin.id == selectedDest.id) {
      selectedOrigin = buildings.firstWhere(
        (b) => b.id != selectedDest.id,
        orElse: () => buildings.first,
      );
    }
    var selectedMode = _mapController.navigationMode;
    final radius = mapTheme.controlBorderRadius;

    await showCampusAdaptivePanel<void>(
      context: context,
      theme: mapTheme,
      dialogMaxWidth: 420.0,
      dialogMaxHeight: 500.0,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(18.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(CampusUiIcons.route, size: 18.0),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: Text(
                          'Ruta',
                          style: mapTheme.titleTextStyle,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          CampusUiIcons.close,
                          size: 18.0,
                          color: mapTheme.textPrimaryColor,
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14.0),
                  DropdownButtonFormField<String>(
                    initialValue: selectedOrigin.id,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Origen',
                      filled: true,
                      fillColor: mapTheme.surfaceMutedColor,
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
                    items: buildings
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text(
                              stripCampusParenthetical(b.name),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      if (id == null) return;
                      setModalState(() {
                        selectedOrigin = buildings.firstWhere(
                          (b) => b.id == id,
                        );
                      });
                    },
                  ),
                  const SizedBox(height: 12.0),
                  DropdownButtonFormField<String>(
                    initialValue: selectedDest.id,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Destino',
                      filled: true,
                      fillColor: mapTheme.surfaceMutedColor,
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
                    items: buildings
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text(
                              stripCampusParenthetical(b.name),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      if (id == null) return;
                      setModalState(() {
                        selectedDest = buildings.firstWhere(
                          (b) => b.id == id,
                        );
                      });
                    },
                  ),
                  const SizedBox(height: 12.0),
                  Wrap(
                    spacing: 6.0,
                    runSpacing: 6.0,
                    children: NavigationMode.values.map((m) {
                      final isCoveredUnavailable =
                          m == NavigationMode.covered &&
                              !_mapController.hasCoveredPaths;
                      final label = switch (m) {
                        NavigationMode.pedestrian => 'Peatonal',
                        NavigationMode.covered => 'Techada',
                        NavigationMode.accessible => 'Accesible',
                        NavigationMode.vehicle => 'Vehicular',
                      };
                      final isSelected = selectedMode == m;
                      return ChoiceChip(
                        label: Text(
                          label,
                          style: TextStyle(
                            color: isCoveredUnavailable
                                ? mapTheme.textSecondaryColor
                                    .withValues(alpha: 0.45)
                                : (isSelected
                                    ? mapTheme.onChipActiveColor
                                    : mapTheme.textPrimaryColor),
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: mapTheme.chipActiveColor,
                        backgroundColor: mapTheme.chipInactiveColor,
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(radius),
                        ),
                        onSelected: isCoveredUnavailable
                            ? null
                            : (_) {
                                setModalState(() => selectedMode = m);
                              },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16.0),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: mapTheme.primaryColor,
                      foregroundColor: mapTheme.onPrimaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 13.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(radius),
                      ),
                    ),
                    icon: const Icon(CampusUiIcons.walk, size: 18.0),
                    label: const Text(
                      'Trazar',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      final route = _mapController.startRouteBetweenBuildings(
                        origin: selectedOrigin,
                        destination: selectedDest,
                        mode: selectedMode,
                      );
                      if (route != null && route.points.isNotEmpty) {
                        final mid = route.points[route.points.length ~/ 2];
                        try {
                          _mapController.mapController.move(mid, 17.0);
                        } catch (_) {}
                      } else {
                        _showFeedback('Sin ruta disponible');
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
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

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!kIsWeb) ...[
              Row(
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
              ),
              const SizedBox(height: 10.0),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: mapTheme.textPrimaryColor,
                  padding: const EdgeInsets.symmetric(
                    vertical: 8.0,
                    horizontal: 6.0,
                  ),
                ),
                icon: const Icon(CampusUiIcons.route, size: 16.0),
                label: const Text(
                  'Ruta',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () => _openRoutePlanner(mapTheme),
              ),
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
        settingsExtraBuilder: _buildSettingsExtra,
        onToggleDarkMode: () =>
            widget.uiState.toggleDarkMode(!widget.uiState.isDarkMode),
        onAttributionTap: (url) {
          _showFeedback(url);
        },
      ),
    );
  }
}
