import 'package:flutter/foundation.dart';

import 'campus_vector_tile_config.dart';

/// Capas de mapa disponibles en el visor del campus USAC.
enum CampusMapLayerType {
  hybrid,
  satellite,
  streets,
  offline,
}

extension CampusMapLayerTypeX on CampusMapLayerType {
  String get id => name;

  String get label {
    switch (this) {
      case CampusMapLayerType.hybrid:
        return 'Híbrido';
      case CampusMapLayerType.satellite:
        return 'Satélite';
      case CampusMapLayerType.streets:
        return 'Calles';
      case CampusMapLayerType.offline:
        return 'Offline';
    }
  }

  /// URL plantilla por defecto (entorno de desarrollo, sin endpoints privados).
  String get urlTemplate =>
      CampusTileSourcesConfig.defaultDevSources.configFor(this)?.urlTemplate ??
      '';

  bool get isSatelliteBased =>
      this == CampusMapLayerType.hybrid ||
      this == CampusMapLayerType.satellite;
}

/// Excepción lanzada cuando se intenta realizar precacheo masivo sobre una
/// fuente de teselas cuya política no lo autoriza (`allowBulkPrecache == false`).
class TilePrecachePolicyException implements Exception {
  final CampusMapLayerType layer;
  final String message;

  const TilePrecachePolicyException({
    required this.layer,
    required this.message,
  });

  @override
  String toString() =>
      'TilePrecachePolicyException(${layer.id}): $message';
}

/// Configuración de una capa individual de teselas y su política de uso/caché.
@immutable
class CampusTileLayerConfig {
  final String urlTemplate;
  final String? overlayUrlTemplate;
  final List<String> subdomains;
  final String attribution;
  final String? attributionUrl;
  final int maxNativeZoom;
  final int maxZoom;
  final bool allowDiskCache;
  final bool allowBulkPrecache;
  final Map<String, String> headers;
  final String userAgentPackageName;

  const CampusTileLayerConfig({
    required this.urlTemplate,
    this.overlayUrlTemplate,
    this.subdomains = const [],
    required this.attribution,
    this.attributionUrl,
    this.maxNativeZoom = 19,
    this.maxZoom = 20,
    this.allowDiskCache = true,
    this.allowBulkPrecache = false,
    this.headers = const {},
    this.userAgentPackageName = 'gt.edu.usac.campus_map',
  });

  CampusTileLayerConfig copyWith({
    String? urlTemplate,
    String? overlayUrlTemplate,
    List<String>? subdomains,
    String? attribution,
    String? attributionUrl,
    int? maxNativeZoom,
    int? maxZoom,
    bool? allowDiskCache,
    bool? allowBulkPrecache,
    Map<String, String>? headers,
    String? userAgentPackageName,
  }) {
    return CampusTileLayerConfig(
      urlTemplate: urlTemplate ?? this.urlTemplate,
      overlayUrlTemplate: overlayUrlTemplate ?? this.overlayUrlTemplate,
      subdomains: subdomains ?? this.subdomains,
      attribution: attribution ?? this.attribution,
      attributionUrl: attributionUrl ?? this.attributionUrl,
      maxNativeZoom: maxNativeZoom ?? this.maxNativeZoom,
      maxZoom: maxZoom ?? this.maxZoom,
      allowDiskCache: allowDiskCache ?? this.allowDiskCache,
      allowBulkPrecache: allowBulkPrecache ?? this.allowBulkPrecache,
      headers: headers ?? this.headers,
      userAgentPackageName: userAgentPackageName ?? this.userAgentPackageName,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CampusTileLayerConfig &&
        other.urlTemplate == urlTemplate &&
        other.overlayUrlTemplate == overlayUrlTemplate &&
        listEquals(other.subdomains, subdomains) &&
        other.attribution == attribution &&
        other.attributionUrl == attributionUrl &&
        other.maxNativeZoom == maxNativeZoom &&
        other.maxZoom == maxZoom &&
        other.allowDiskCache == allowDiskCache &&
        other.allowBulkPrecache == allowBulkPrecache &&
        mapEquals(other.headers, headers) &&
        other.userAgentPackageName == userAgentPackageName;
  }

  @override
  int get hashCode => Object.hash(
        urlTemplate,
        overlayUrlTemplate,
        Object.hashAll(subdomains),
        attribution,
        attributionUrl,
        maxNativeZoom,
        maxZoom,
        allowDiskCache,
        allowBulkPrecache,
        Object.hashAllUnordered(
          headers.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        userAgentPackageName,
      );
}

/// Conjunto configurable de proveedores de teselas por tipo de capa y sus
/// atribuciones legales obligatorias.
@immutable
class CampusTileSourcesConfig {
  static const String _defaultOsmAttribution = '© OpenStreetMap contributors';
  static const String _defaultOsmUrl = 'https://www.openstreetmap.org/copyright';
  static const String _defaultEsriAttribution =
      'Tiles © Esri — Esri, Maxar, Earthstar Geographics';
  static const String _defaultEsriUrl = 'https://www.esri.com/';

  static const CampusTileLayerConfig _devHybrid = CampusTileLayerConfig(
    urlTemplate:
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    overlayUrlTemplate:
        'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
    subdomains: [],
    attribution: _defaultEsriAttribution,
    attributionUrl: _defaultEsriUrl,
    maxNativeZoom: 19,
    maxZoom: 20,
    allowDiskCache: true,
    allowBulkPrecache: false,
  );
  static const CampusTileLayerConfig _devSatellite = CampusTileLayerConfig(
    urlTemplate:
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    subdomains: [],
    attribution: _defaultEsriAttribution,
    attributionUrl: _defaultEsriUrl,
    maxNativeZoom: 19,
    maxZoom: 20,
    allowDiskCache: true,
    allowBulkPrecache: false,
  );
  static const CampusTileLayerConfig _devStreets = CampusTileLayerConfig(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    subdomains: [],
    attribution: _defaultOsmAttribution,
    attributionUrl: _defaultOsmUrl,
    maxNativeZoom: 19,
    maxZoom: 20,
    allowDiskCache: true,
    allowBulkPrecache: false,
  );

  final CampusTileLayerConfig? hybrid;
  final CampusTileLayerConfig? satellite;
  final CampusTileLayerConfig? streets;
  final CampusVectorTileConfig? vectorConfig;
  final String offlineAttribution;
  final String? offlineAttributionUrl;
  final String? _userAgentOverride;

  const CampusTileSourcesConfig({
    this.hybrid,
    this.satellite,
    this.streets,
    this.vectorConfig,
    this.offlineAttribution =
        'Cartografía Campus USAC © OpenStreetMap contributors',
    this.offlineAttributionUrl = _defaultOsmUrl,
  }) : _userAgentOverride = null;

  /// Configuración por defecto para desarrollo local (OSM + Esri público).
  ///
  /// Mantiene `allowBulkPrecache: false` para respetar las políticas de uso de
  /// los servidores públicos. En producción comercial debe configurarse un
  /// proveedor autorizado como MapTiler, Mapbox, Stadia Maps o `selfHosted`.
  const CampusTileSourcesConfig.developmentDefaults({
    String? userAgentPackageName,
    this.vectorConfig,
  })  : hybrid = _devHybrid,
        satellite = _devSatellite,
        streets = _devStreets,
        offlineAttribution =
            'Cartografía Campus USAC © OpenStreetMap contributors',
        offlineAttributionUrl = _defaultOsmUrl,
        _userAgentOverride = userAgentPackageName;

  static const CampusTileSourcesConfig defaultDevSources =
      CampusTileSourcesConfig.developmentDefaults();

  /// Preset comercial para MapTiler Cloud (calles, satélite e híbrido).
  factory CampusTileSourcesConfig.mapTiler({
    required String apiKey,
    String userAgentPackageName = 'gt.edu.usac.campus_map',
    bool allowBulkPrecache = false,
  }) {
    const attr = '© MapTiler © OpenStreetMap contributors';
    const attrUrl = 'https://www.maptiler.com/copyright/';
    return CampusTileSourcesConfig(
      streets: CampusTileLayerConfig(
        urlTemplate:
            'https://api.maptiler.com/maps/streets-v2/{z}/{x}/{y}.png?key=$apiKey',
        attribution: attr,
        attributionUrl: attrUrl,
        maxNativeZoom: 20,
        maxZoom: 20,
        allowDiskCache: true,
        allowBulkPrecache: allowBulkPrecache,
        userAgentPackageName: userAgentPackageName,
      ),
      satellite: CampusTileLayerConfig(
        urlTemplate:
            'https://api.maptiler.com/tiles/satellite-v2/{z}/{x}/{y}.jpg?key=$apiKey',
        attribution: attr,
        attributionUrl: attrUrl,
        maxNativeZoom: 20,
        maxZoom: 20,
        allowDiskCache: true,
        allowBulkPrecache: allowBulkPrecache,
        userAgentPackageName: userAgentPackageName,
      ),
      hybrid: CampusTileLayerConfig(
        urlTemplate:
            'https://api.maptiler.com/maps/hybrid/{z}/{x}/{y}.jpg?key=$apiKey',
        attribution: attr,
        attributionUrl: attrUrl,
        maxNativeZoom: 20,
        maxZoom: 20,
        allowDiskCache: true,
        allowBulkPrecache: allowBulkPrecache,
        userAgentPackageName: userAgentPackageName,
      ),
    );
  }

  /// Preset comercial para Mapbox Static Tiles API.
  factory CampusTileSourcesConfig.mapbox({
    required String accessToken,
    String userAgentPackageName = 'gt.edu.usac.campus_map',
    bool allowBulkPrecache = false,
  }) {
    const attr = '© Mapbox © OpenStreetMap contributors';
    const attrUrl = 'https://www.mapbox.com/about/maps/';
    return CampusTileSourcesConfig(
      streets: CampusTileLayerConfig(
        urlTemplate:
            'https://api.mapbox.com/styles/v1/mapbox/streets-v12/tiles/256/{z}/{x}/{y}@2x?access_token=$accessToken',
        attribution: attr,
        attributionUrl: attrUrl,
        maxNativeZoom: 20,
        maxZoom: 20,
        allowDiskCache: true,
        allowBulkPrecache: allowBulkPrecache,
        userAgentPackageName: userAgentPackageName,
      ),
      satellite: CampusTileLayerConfig(
        urlTemplate:
            'https://api.mapbox.com/styles/v1/mapbox/satellite-v9/tiles/256/{z}/{x}/{y}@2x?access_token=$accessToken',
        attribution: attr,
        attributionUrl: attrUrl,
        maxNativeZoom: 20,
        maxZoom: 20,
        allowDiskCache: true,
        allowBulkPrecache: allowBulkPrecache,
        userAgentPackageName: userAgentPackageName,
      ),
      hybrid: CampusTileLayerConfig(
        urlTemplate:
            'https://api.mapbox.com/styles/v1/mapbox/satellite-streets-v12/tiles/256/{z}/{x}/{y}@2x?access_token=$accessToken',
        attribution: attr,
        attributionUrl: attrUrl,
        maxNativeZoom: 20,
        maxZoom: 20,
        allowDiskCache: true,
        allowBulkPrecache: allowBulkPrecache,
        userAgentPackageName: userAgentPackageName,
      ),
    );
  }

  /// Preset comercial para Stadia Maps (calles).
  factory CampusTileSourcesConfig.stadiaMaps({
    required String apiKey,
    String userAgentPackageName = 'gt.edu.usac.campus_map',
    bool allowBulkPrecache = false,
  }) {
    const attr = '© Stadia Maps © OpenMapTiles © OpenStreetMap contributors';
    const attrUrl = 'https://stadiamaps.com/attribution/';
    return CampusTileSourcesConfig(
      streets: CampusTileLayerConfig(
        urlTemplate:
            'https://tiles.stadiamaps.com/tiles/osm_bright/{z}/{x}/{y}.png?api_key=$apiKey',
        attribution: attr,
        attributionUrl: attrUrl,
        maxNativeZoom: 20,
        maxZoom: 20,
        allowDiskCache: true,
        allowBulkPrecache: allowBulkPrecache,
        userAgentPackageName: userAgentPackageName,
      ),
    );
  }

  /// Preset para servidores auto-alojados (ej. Cloudflare R2, S3, TileServer GL).
  factory CampusTileSourcesConfig.selfHosted({
    required String streetsUrlTemplate,
    String? satelliteUrlTemplate,
    String? hybridUrlTemplate,
    String? hybridOverlayUrlTemplate,
    List<String> subdomains = const [],
    String attribution = _defaultOsmAttribution,
    String? attributionUrl = _defaultOsmUrl,
    Map<String, String> headers = const {},
    String userAgentPackageName = 'gt.edu.usac.campus_map',
    bool allowDiskCache = true,
    bool allowBulkPrecache = true,
    int maxNativeZoom = 19,
    int maxZoom = 20,
  }) {
    CampusTileLayerConfig buildConfig(String url, {String? overlay}) {
      return CampusTileLayerConfig(
        urlTemplate: url,
        overlayUrlTemplate: overlay,
        subdomains: subdomains,
        attribution: attribution,
        attributionUrl: attributionUrl,
        maxNativeZoom: maxNativeZoom,
        maxZoom: maxZoom,
        allowDiskCache: allowDiskCache,
        allowBulkPrecache: allowBulkPrecache,
        headers: headers,
        userAgentPackageName: userAgentPackageName,
      );
    }

    return CampusTileSourcesConfig(
      streets: buildConfig(streetsUrlTemplate),
      satellite: satelliteUrlTemplate != null
          ? buildConfig(satelliteUrlTemplate)
          : null,
      hybrid: hybridUrlTemplate != null
          ? buildConfig(hybridUrlTemplate, overlay: hybridOverlayUrlTemplate)
          : null,
      offlineAttribution: attribution,
      offlineAttributionUrl: attributionUrl,
    );
  }

  CampusTileLayerConfig? configFor(CampusMapLayerType layer) {
    final base = switch (layer) {
      CampusMapLayerType.hybrid => hybrid,
      CampusMapLayerType.satellite => satellite,
      CampusMapLayerType.streets => streets,
      CampusMapLayerType.offline => null,
    };
    if (base == null) return null;
    if (_userAgentOverride != null && _userAgentOverride.isNotEmpty) {
      return base.copyWith(userAgentPackageName: _userAgentOverride);
    }
    return base;
  }

  String attributionFor(CampusMapLayerType layer, {bool? useVector}) {
    if (layer == CampusMapLayerType.offline) {
      return offlineAttribution;
    }
    final effectiveVector = useVector ?? (vectorConfig != null);
    if (layer == CampusMapLayerType.streets &&
        effectiveVector &&
        vectorConfig != null) {
      return vectorConfig!.attribution;
    }
    return configFor(layer)?.attribution ?? offlineAttribution;
  }

  String? attributionUrlFor(CampusMapLayerType layer, {bool? useVector}) {
    if (layer == CampusMapLayerType.offline) {
      return offlineAttributionUrl;
    }
    final effectiveVector = useVector ?? (vectorConfig != null);
    if (layer == CampusMapLayerType.streets &&
        effectiveVector &&
        vectorConfig != null) {
      return vectorConfig!.attributionUrl;
    }
    return configFor(layer)?.attributionUrl ?? offlineAttributionUrl;
  }

  bool canPrecache(CampusMapLayerType layer) {
    if (layer == CampusMapLayerType.offline) return false;
    return configFor(layer)?.allowBulkPrecache ?? false;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CampusTileSourcesConfig &&
        other.hybrid == hybrid &&
        other.satellite == satellite &&
        other.streets == streets &&
        other.vectorConfig == vectorConfig &&
        other.offlineAttribution == offlineAttribution &&
        other.offlineAttributionUrl == offlineAttributionUrl &&
        other._userAgentOverride == _userAgentOverride;
  }

  @override
  int get hashCode => Object.hash(
        hybrid,
        satellite,
        streets,
        vectorConfig,
        offlineAttribution,
        offlineAttributionUrl,
        _userAgentOverride,
      );
}
