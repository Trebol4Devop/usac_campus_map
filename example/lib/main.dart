import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide NavigationMode;
import 'package:latlong2/latlong.dart';
import 'package:usac_campus_map/usac_campus_map.dart';

import 'gpx_preview.dart';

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
  late final Future<List<GpxPreview>> _gpxTracks;
  late final Future<Map<String, List<List<LatLng>>>> _testGraphRoutes;
  final Set<String> _visibleGpxTracks = {};
  bool _showGeneratedGraph = false;

  // Para desarrollo usa OSM + Esri público con allowBulkPrecache: false y
  // OpenFreeMap para la capa vectorial. Antes de publicar en producción
  // comercial, configura un proveedor autorizado (.mapTiler, .mapbox, etc.).
  CampusTileSourcesConfig _buildTileSources(bool useVectorTiles) {
    return CampusTileSourcesConfig.developmentDefaults(
      userAgentPackageName: 'gt.edu.usac.campus_map.example',
      vectorConfig:
          useVectorTiles ? CampusVectorTileConfig.openFreeMap() : null,
    );
  }

  @override
  void initState() {
    super.initState();
    _mapController = UsacCampusMapController(
      tileSources: _buildTileSources(widget.uiState.useVectorTiles),
    );
    _gpxTracks = _loadGpxTracks();
    _testGraphRoutes = GpxPreview.loadTestGraphRoutes();
    _mapController.loadData();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<List<GpxPreview>> _loadGpxTracks() async {
    if (!_mapController.isLoaded) {
      await _mapController.loadData();
    }
    return GpxPreview.load(campusBoundary: _mapController.boundary);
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
      body: FutureBuilder<List<GpxPreview>>(
        future: _gpxTracks,
        builder: (context, snapshot) {
          final tracks = snapshot.data ?? const <GpxPreview>[];
          final availableLabels = tracks.map((track) => track.label).toSet();
          _visibleGpxTracks.removeWhere(
            (label) => !availableLabels.contains(label),
          );
          if (tracks.isNotEmpty && _visibleGpxTracks.isEmpty) {
            _visibleGpxTracks.addAll(availableLabels);
          }

          return FutureBuilder<Map<String, List<List<LatLng>>>>(
            future: _testGraphRoutes,
            builder: (context, graphSnapshot) => Stack(
              children: [
                Positioned.fill(
                  child: UsacCampusMap(
                    controller: _mapController,
                    theme: mapTheme,
                    customMapLayers: [
                      ...GpxPreview.layers(
                        tracks,
                        visibleTrackLabels: _visibleGpxTracks,
                      ),
                      if (_showGeneratedGraph)
                        ...GpxPreview.testGraphLayers(
                          graphSnapshot.data ?? const {},
                          visibleTrackLabels: _visibleGpxTracks,
                        ),
                    ],
                    settingsExtraBuilder: kIsWeb ? null : _buildSettingsExtra,
                    onAttributionTap: (url) {
                      _showFeedback(url);
                    },
                  ),
                ),
                if (tracks.isNotEmpty)
                  Positioned(
                    right: 16,
                    bottom: 90,
                    child: _buildGpxLegend(tracks),
                  )
                else if (snapshot.connectionState == ConnectionState.done)
                  Positioned(
                    right: 16,
                    bottom: 90,
                    child: _buildGpxLoadWarning(snapshot.hasError),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildGpxLegend(List<GpxPreview> tracks) {
    final allVisible = tracks.every(
      (track) => _visibleGpxTracks.contains(track.label),
    );

    return Material(
      color: Colors.white.withValues(alpha: 0.96),
      elevation: 6,
      borderRadius: BorderRadius.circular(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 265, maxHeight: 310),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Recorridos GPX',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        if (allVisible) {
                          _visibleGpxTracks.clear();
                        } else {
                          _visibleGpxTracks
                            ..clear()
                            ..addAll(tracks.map((track) => track.label));
                        }
                      });
                    },
                    child: Text(allVisible ? 'Ocultar todos' : 'Mostrar todos'),
                  ),
                ],
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Prueba de rutas',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Grafo peatonal generado · solo visual',
                  style: TextStyle(fontSize: 10),
                ),
                value: _showGeneratedGraph,
                onChanged: (value) =>
                    setState(() => _showGeneratedGraph = value),
              ),
              for (var i = 0; i < tracks.length; i++)
                InkWell(
                  onTap: () {
                    setState(() {
                      final label = tracks[i].label;
                      if (!_visibleGpxTracks.add(label)) {
                        _visibleGpxTracks.remove(label);
                      }
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _visibleGpxTracks.contains(tracks[i].label),
                          visualDensity: VisualDensity.compact,
                          activeColor:
                              GpxPreview.colors[i % GpxPreview.colors.length],
                          onChanged: (visible) {
                            setState(() {
                              if (visible == true) {
                                _visibleGpxTracks.add(tracks[i].label);
                              } else {
                                _visibleGpxTracks.remove(tracks[i].label);
                              }
                            });
                          },
                        ),
                        Container(
                          width: 18,
                          height: 4,
                          decoration: BoxDecoration(
                            color:
                                GpxPreview.colors[i % GpxPreview.colors.length],
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tracks[i].label,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Text(
                          '${tracks[i].displaySegments.fold<int>(0, (sum, segment) => sum + segment.length)} / ${tracks[i].points.length} pts',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGpxLoadWarning(bool hasError) {
    return Material(
      color: Colors.white,
      elevation: 4,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          hasError
              ? 'No se pudieron cargar los recorridos GPX'
              : 'No se encontraron recorridos GPX',
          style: const TextStyle(fontSize: 12),
        ),
      ),
    );
  }
}
