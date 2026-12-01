import 'package:flutter/foundation.dart';

/// Estilos Mapbox/MapLibre Style JSON compatibles con `vector_tile_renderer`
/// para renderizado vectorial nítido en modo claro y oscuro.
abstract final class CampusVectorMapStyles {
  static Map<String, dynamic> light({String sourceName = 'openmaptiles'}) {
    return {
      'version': 8,
      'id': 'usac-vector-light',
      'metadata': {'version': '1.0'},
      'sources': {
        sourceName: {'type': 'vector'},
      },
      'layers': [
        {
          'id': 'background',
          'type': 'background',
          'paint': {'background-color': '#F3F4F6'},
        },
        {
          'id': 'park',
          'type': 'fill',
          'source': sourceName,
          'source-layer': 'park',
          'paint': {'fill-color': '#D8EAD2'},
        },
        {
          'id': 'landuse',
          'type': 'fill',
          'source': sourceName,
          'source-layer': 'landuse',
          'paint': {'fill-color': '#E5E7EB'},
        },
        {
          'id': 'water',
          'type': 'fill',
          'source': sourceName,
          'source-layer': 'water',
          'paint': {'fill-color': '#BBD7F0'},
        },
        {
          'id': 'building',
          'type': 'fill',
          'source': sourceName,
          'source-layer': 'building',
          'paint': {
            'fill-color': '#DFE3E8',
            'fill-outline-color': '#CBD5E1',
          },
        },
        {
          'id': 'transportation',
          'type': 'line',
          'source': sourceName,
          'source-layer': 'transportation',
          'paint': {
            'line-color': '#FFFFFF',
            'line-width': 2.0,
          },
        },
        {
          'id': 'transportation_name',
          'type': 'symbol',
          'source': sourceName,
          'source-layer': 'transportation_name',
          'layout': {
            'text-field': '{name}',
            'text-size': 11,
          },
          'paint': {
            'text-color': '#374151',
            'text-halo-color': '#FFFFFF',
            'text-halo-width': 1.2,
          },
        },
        {
          'id': 'place',
          'type': 'symbol',
          'source': sourceName,
          'source-layer': 'place',
          'layout': {
            'text-field': '{name}',
            'text-size': 12,
          },
          'paint': {
            'text-color': '#111827',
            'text-halo-color': '#FFFFFF',
            'text-halo-width': 1.4,
          },
        },
      ],
    };
  }

  static Map<String, dynamic> dark({String sourceName = 'openmaptiles'}) {
    return {
      'version': 8,
      'id': 'usac-vector-dark',
      'metadata': {'version': '1.0'},
      'sources': {
        sourceName: {'type': 'vector'},
      },
      'layers': [
        {
          'id': 'background',
          'type': 'background',
          'paint': {'background-color': '#111827'},
        },
        {
          'id': 'park',
          'type': 'fill',
          'source': sourceName,
          'source-layer': 'park',
          'paint': {'fill-color': '#183024'},
        },
        {
          'id': 'landuse',
          'type': 'fill',
          'source': sourceName,
          'source-layer': 'landuse',
          'paint': {'fill-color': '#1B2230'},
        },
        {
          'id': 'water',
          'type': 'fill',
          'source': sourceName,
          'source-layer': 'water',
          'paint': {'fill-color': '#172E4A'},
        },
        {
          'id': 'building',
          'type': 'fill',
          'source': sourceName,
          'source-layer': 'building',
          'paint': {
            'fill-color': '#232C3B',
            'fill-outline-color': '#374151',
          },
        },
        {
          'id': 'transportation',
          'type': 'line',
          'source': sourceName,
          'source-layer': 'transportation',
          'paint': {
            'line-color': '#374151',
            'line-width': 2.0,
          },
        },
        {
          'id': 'transportation_name',
          'type': 'symbol',
          'source': sourceName,
          'source-layer': 'transportation_name',
          'layout': {
            'text-field': '{name}',
            'text-size': 11,
          },
          'paint': {
            'text-color': '#D1D5DB',
            'text-halo-color': '#111827',
            'text-halo-width': 1.2,
          },
        },
        {
          'id': 'place',
          'type': 'symbol',
          'source': sourceName,
          'source-layer': 'place',
          'layout': {
            'text-field': '{name}',
            'text-size': 12,
          },
          'paint': {
            'text-color': '#F3F4F6',
            'text-halo-color': '#111827',
            'text-halo-width': 1.4,
          },
        },
      ],
    };
  }
}

/// Configuración para renderizar teselas vectoriales (MVT/PBF o archivo PMTiles)
/// con etiquetas legibles al rotar y estilos claro/oscuro.
@immutable
class CampusVectorTileConfig {
  final String? pmtilesSource;
  final String? urlTemplate;
  final String? tileJsonUrl;
  final String sourceName;
  final String attribution;
  final String? attributionUrl;
  final Map<String, String> headers;
  final int maximumZoom;
  final Map<String, dynamic>? lightStyleJson;
  final Map<String, dynamic>? darkStyleJson;

  const CampusVectorTileConfig({
    this.pmtilesSource,
    this.urlTemplate,
    this.tileJsonUrl,
    this.sourceName = 'openmaptiles',
    this.attribution = '© OpenStreetMap contributors',
    this.attributionUrl = 'https://www.openstreetmap.org/copyright',
    this.headers = const {},
    this.maximumZoom = 14,
    this.lightStyleJson,
    this.darkStyleJson,
  });

  bool get isPmtiles => pmtilesSource != null && pmtilesSource!.isNotEmpty;
  bool get isNetworkMvt => urlTemplate != null && urlTemplate!.isNotEmpty;
  bool get isTileJson => tileJsonUrl != null && tileJsonUrl!.isNotEmpty;

  /// Configura una fuente PMTiles (URL HTTP con range requests o ruta local).
  const CampusVectorTileConfig.pmtiles({
    required String source,
    this.sourceName = 'protomaps',
    this.attribution = '© OpenStreetMap contributors',
    this.attributionUrl = 'https://www.openstreetmap.org/copyright',
    this.headers = const {},
    this.maximumZoom = 14,
    this.lightStyleJson,
    this.darkStyleJson,
  })  : pmtilesSource = source,
        urlTemplate = null,
        tileJsonUrl = null;

  /// Configura un endpoint MVT/PBF estándar.
  const CampusVectorTileConfig.mvtNetwork({
    required this.urlTemplate,
    this.sourceName = 'openmaptiles',
    this.attribution = '© OpenStreetMap contributors',
    this.attributionUrl = 'https://www.openstreetmap.org/copyright',
    this.headers = const {},
    this.maximumZoom = 14,
    this.lightStyleJson,
    this.darkStyleJson,
  })  : pmtilesSource = null,
        tileJsonUrl = null;

  /// Configura un endpoint TileJSON v3 que expone plantilla `.pbf` dinámica.
  const CampusVectorTileConfig.tileJson({
    required String this.tileJsonUrl,
    this.sourceName = 'openmaptiles',
    this.attribution = '© OpenStreetMap contributors',
    this.attributionUrl = 'https://www.openstreetmap.org/copyright',
    this.headers = const {},
    this.maximumZoom = 14,
    this.lightStyleJson,
    this.darkStyleJson,
  })  : pmtilesSource = null,
        urlTemplate = null;

  /// Preset gratuito con teselas vectoriales OpenMapTiles vía OpenFreeMap.
  factory CampusVectorTileConfig.openFreeMap({
    String userAgent = 'usac_campus_map/0.5.1 (gt.edu.usac.campus_map)',
    Map<String, dynamic>? lightStyleJson,
    Map<String, dynamic>? darkStyleJson,
  }) {
    return CampusVectorTileConfig.tileJson(
      tileJsonUrl: 'https://tiles.openfreemap.org/planet',
      sourceName: 'openmaptiles',
      attribution:
          '© OpenFreeMap © OpenMapTiles © OpenStreetMap contributors',
      attributionUrl: 'https://openfreemap.org/',
      headers: {'User-Agent': userAgent},
      maximumZoom: 14,
      lightStyleJson: lightStyleJson,
      darkStyleJson: darkStyleJson,
    );
  }

  /// Preset comercial vectorial para MapTiler (`v3/{z}/{x}/{y}.pbf`).
  factory CampusVectorTileConfig.mapTiler({
    required String apiKey,
    Map<String, dynamic>? lightStyleJson,
    Map<String, dynamic>? darkStyleJson,
  }) {
    return CampusVectorTileConfig.mvtNetwork(
      urlTemplate:
          'https://api.maptiler.com/tiles/v3/{z}/{x}/{y}.pbf?key=$apiKey',
      sourceName: 'openmaptiles',
      attribution: '© MapTiler © OpenStreetMap contributors',
      attributionUrl: 'https://www.maptiler.com/copyright/',
      maximumZoom: 14,
      lightStyleJson: lightStyleJson,
      darkStyleJson: darkStyleJson,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CampusVectorTileConfig &&
        other.pmtilesSource == pmtilesSource &&
        other.urlTemplate == urlTemplate &&
        other.tileJsonUrl == tileJsonUrl &&
        other.sourceName == sourceName &&
        other.attribution == attribution &&
        other.attributionUrl == attributionUrl &&
        mapEquals(other.headers, headers) &&
        other.maximumZoom == maximumZoom;
  }

  @override
  int get hashCode => Object.hash(
        pmtilesSource,
        urlTemplate,
        tileJsonUrl,
        sourceName,
        attribution,
        attributionUrl,
        Object.hashAllUnordered(
          headers.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        maximumZoom,
      );
}
