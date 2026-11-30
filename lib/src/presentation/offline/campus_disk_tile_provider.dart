import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../core/offline/tile_coordinates.dart';
import '../../models/campus_tile_config.dart';

export '../../models/campus_tile_config.dart'
    show CampusMapLayerType, CampusMapLayerTypeX;

/// Proveedor de teselas con estrategia cache-first persistente en disco.
///
/// Organiza las teselas en `<baseDir>/map_tiles_cache/<namespace>/<z>/<x>/<y>.tile`,
/// respeta las políticas comerciales (`allowDiskCache` y `allowBulkPrecache`) de
/// [CampusTileLayerConfig] y maneja fallos de red silenciosamente devolviendo
/// una tesela transparente para evitar bloqueos sin conexión.
class CampusDiskTileProvider extends TileProvider {
  static const List<String> defaultSubdomains = [];
  static const String defaultUserAgent = 'edu.usac.campus_map';
  static const Duration _requestTimeout = Duration(seconds: 8);

  final CampusMapLayerType layer;
  final CampusTileLayerConfig? tileConfig;
  final String? cacheNamespace;
  final bool useOverlayTemplate;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final Future<Directory> Function()? _baseDirectoryResolver;

  Future<Directory>? _cachedBaseDirFuture;

  CampusDiskTileProvider({
    required this.layer,
    this.tileConfig,
    this.cacheNamespace,
    this.useOverlayTemplate = false,
    http.Client? httpClient,
    Future<Directory> Function()? baseDirectoryResolver,
    super.headers,
  })  : _httpClient = httpClient ?? http.Client(),
        _ownsHttpClient = httpClient == null,
        _baseDirectoryResolver = baseDirectoryResolver;

  CampusTileLayerConfig? get effectiveConfig =>
      tileConfig ?? CampusTileSourcesConfig.defaultDevSources.configFor(layer);

  bool get _diskCacheSupported => !kIsWeb || _baseDirectoryResolver != null;

  String _resolveNamespace(CampusMapLayerType targetLayer) {
    if (cacheNamespace != null && cacheNamespace!.isNotEmpty) {
      return cacheNamespace!;
    }
    return useOverlayTemplate ? '${targetLayer.id}_overlay' : targetLayer.id;
  }

  Future<Directory> _resolveBaseDirectory() {
    return _cachedBaseDirFuture ??= _getOrFallbackDirectory();
  }

  Future<Directory> _getOrFallbackDirectory() async {
    final resolver = _baseDirectoryResolver;
    if (resolver != null) {
      return resolver();
    }
    try {
      return await getApplicationSupportDirectory();
    } catch (_) {
      return Directory.systemTemp;
    }
  }

  Future<Directory> getCacheRootDirectory() async {
    final base = await _resolveBaseDirectory();
    return Directory('${base.path}${Platform.pathSeparator}map_tiles_cache');
  }

  Future<File> _tileFileFor(
    CampusMapLayerType targetLayer,
    int z,
    int x,
    int y,
  ) async {
    final root = await getCacheRootDirectory();
    final sep = Platform.pathSeparator;
    final namespace = _resolveNamespace(targetLayer);
    return File('${root.path}$sep$namespace$sep$z$sep$x$sep$y.tile');
  }

  CampusTileLayerConfig? _resolveConfigFor(
    CampusMapLayerType targetLayer, {
    CampusTileLayerConfig? configOverride,
  }) {
    if (configOverride != null) return configOverride;
    if (targetLayer == layer) return effectiveConfig;
    return CampusTileSourcesConfig.defaultDevSources.configFor(targetLayer);
  }

  String _buildTileUrl(
    CampusMapLayerType targetLayer,
    int z,
    int x,
    int y, {
    CampusTileLayerConfig? configOverride,
  }) {
    final cfg = _resolveConfigFor(targetLayer, configOverride: configOverride);
    final rawTemplate =
        useOverlayTemplate ? cfg?.overlayUrlTemplate : cfg?.urlTemplate;
    if (rawTemplate == null || rawTemplate.isEmpty) {
      return '';
    }

    var resolved = rawTemplate
        .replaceAll('{x}', '$x')
        .replaceAll('{y}', '$y')
        .replaceAll('{z}', '$z');

    if (resolved.contains('{s}')) {
      final subs = cfg?.subdomains ?? defaultSubdomains;
      final sub = subs.isNotEmpty ? subs[(x + y).abs() % subs.length] : '';
      resolved = resolved.replaceAll('{s}', sub);
    }

    return resolved;
  }

  Map<String, String> _buildRequestHeaders(CampusTileLayerConfig? cfg) {
    final merged = <String, String>{
      if (cfg != null) ...cfg.headers,
      ...headers,
    };
    if (kIsWeb) {
      merged.removeWhere((key, _) => key.toLowerCase() == 'user-agent');
      return merged;
    }
    final cfgUa = cfg?.userAgentPackageName;
    final tileCfgUa = tileConfig?.userAgentPackageName;
    final effectiveUserAgent = (cfgUa != null && cfgUa.isNotEmpty)
        ? cfgUa
        : (tileCfgUa != null && tileCfgUa.isNotEmpty)
            ? tileCfgUa
            : defaultUserAgent;
    return {
      'User-Agent': effectiveUserAgent,
      ...merged,
    };
  }

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final cfg = effectiveConfig;
    final template =
        (useOverlayTemplate ? cfg?.overlayUrlTemplate : cfg?.urlTemplate) ?? '';
    return _DiskCachedTileImageProvider(
      provider: this,
      layer: layer,
      namespace: _resolveNamespace(layer),
      templateKey: template,
      z: coordinates.z,
      x: coordinates.x,
      y: coordinates.y,
    );
  }

  Future<Uint8List> _loadTileBytes({
    required CampusMapLayerType targetLayer,
    required int z,
    required int x,
    required int y,
  }) async {
    if (targetLayer == CampusMapLayerType.offline) {
      return TileProvider.transparentImage;
    }

    final cfg = _resolveConfigFor(targetLayer);
    final allowDiskCache = cfg?.allowDiskCache ?? true;
    final canUseDisk = _diskCacheSupported && allowDiskCache;
    final url = _buildTileUrl(targetLayer, z, x, y, configOverride: cfg);
    if (url.isEmpty) {
      return TileProvider.transparentImage;
    }

    File? file;
    if (canUseDisk) {
      // 1. Estrategia cache-first: leer desde disco sin requerir internet.
      try {
        file = await _tileFileFor(targetLayer, z, x, y);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          if (bytes.isNotEmpty) {
            return bytes;
          }
        }
      } catch (_) {
        file = null;
      }
    }

    // 2. Si no existe en disco (o el caché en disco está deshabilitado / Web), descargar.
    try {
      final reqHeaders = _buildRequestHeaders(cfg);
      final response = await _httpClient
          .get(
            Uri.parse(url),
            headers: reqHeaders.isEmpty ? null : reqHeaders,
          )
          .timeout(_requestTimeout);

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final bytes = response.bodyBytes;
        if (canUseDisk && file != null) {
          try {
            await file.parent.create(recursive: true);
            await file.writeAsBytes(bytes, flush: false);
          } catch (_) {
            // Si falla la escritura en disco, igual mostramos la imagen en memoria.
          }
        }
        return bytes;
      }
    } catch (_) {
      // Sin conexión o timeout: fallo silencioso sin crashear el mapa.
    }

    return TileProvider.transparentImage;
  }

  /// Descarga en lotes controlados las teselas de [targetLayer] dentro del
  /// perímetro del Campus Central USAC para los niveles [minZoom]..[maxZoom].
  ///
  /// Lanza [TilePrecachePolicyException] si la configuración efectiva no
  /// autoriza el precacheo masivo (`allowBulkPrecache == false`).
  Future<void> precacheArea({
    required CampusMapLayerType targetLayer,
    CampusTileLayerConfig? configOverride,
    double minLat = 14.5755,
    double maxLat = 14.5908,
    double minLng = -90.5605,
    double maxLng = -90.5445,
    int minZoom = 15,
    int maxZoom = 19,
    int concurrency = 5,
    void Function(double progress)? onProgress,
  }) async {
    if (targetLayer == CampusMapLayerType.offline) {
      onProgress?.call(1.0);
      return;
    }

    final resolvedConfig = _resolveConfigFor(
      targetLayer,
      configOverride: configOverride,
    );

    if (resolvedConfig == null || !resolvedConfig.allowBulkPrecache) {
      throw TilePrecachePolicyException(
        layer: targetLayer,
        message:
            'La fuente configurada para "${targetLayer.label}" no autoriza descarga masiva offline (allowBulkPrecache == false).',
      );
    }

    if (!_diskCacheSupported) {
      throw TilePrecachePolicyException(
        layer: targetLayer,
        message:
            'El caché persistente en disco no está disponible en plataforma Web.',
      );
    }

    final template = useOverlayTemplate
        ? resolvedConfig.overlayUrlTemplate
        : resolvedConfig.urlTemplate;
    if (template == null || template.isEmpty) {
      onProgress?.call(1.0);
      return;
    }

    final tiles = <TileIndex>[];
    for (var z = minZoom; z <= maxZoom; z++) {
      tiles.addAll(
        TileIndex.getTilesInBounds(
          minLat: minLat,
          minLng: minLng,
          maxLat: maxLat,
          maxLng: maxLng,
          zoom: z,
        ),
      );
    }

    if (tiles.isEmpty) {
      onProgress?.call(1.0);
      return;
    }

    final total = tiles.length;
    var completed = 0;
    var cursor = 0;
    final workerCount = concurrency.clamp(1, 6);
    final requestHeaders = _buildRequestHeaders(resolvedConfig);

    Future<void> worker() async {
      while (true) {
        if (cursor >= tiles.length) break;
        final tile = tiles[cursor++];

        try {
          final file = await _tileFileFor(targetLayer, tile.z, tile.x, tile.y);
          final alreadyCached =
              await file.exists() && (await file.length()) > 0;
          if (!alreadyCached) {
            final url = _buildTileUrl(
              targetLayer,
              tile.z,
              tile.x,
              tile.y,
              configOverride: resolvedConfig,
            );
            if (url.isNotEmpty) {
              final response = await _httpClient
                  .get(
                    Uri.parse(url),
                    headers: requestHeaders.isEmpty ? null : requestHeaders,
                  )
                  .timeout(_requestTimeout);

              if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
                await file.parent.create(recursive: true);
                await file.writeAsBytes(response.bodyBytes, flush: false);
              }
            }
          }
        } catch (_) {
          // Omitir teselas fallidas silenciosamente para no interrumpir el lote.
        } finally {
          completed++;
          if (completed == total || completed % 5 == 0) {
            onProgress?.call((completed / total).clamp(0.0, 1.0));
          }
        }
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
    onProgress?.call(1.0);
  }

  /// Calcula el tamaño total ocupado en disco por el caché de teselas en bytes.
  Future<int> getCacheSizeBytes() async {
    if (!_diskCacheSupported) return 0;
    try {
      final root = await getCacheRootDirectory();
      if (!await root.exists()) return 0;

      var totalBytes = 0;
      await for (final entity
          in root.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          try {
            totalBytes += await entity.length();
          } catch (_) {}
        }
      }
      return totalBytes;
    } catch (_) {
      return 0;
    }
  }

  /// Elimina todas las teselas almacenadas en disco y limpia la caché de imágenes en memoria.
  Future<void> clearCache() async {
    if (_diskCacheSupported) {
      try {
        final root = await getCacheRootDirectory();
        if (await root.exists()) {
          await root.delete(recursive: true);
        }
      } catch (_) {}
    }
    try {
      PaintingBinding.instance.imageCache.clear();
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_ownsHttpClient) {
      _httpClient.close();
    }
    super.dispose();
  }
}

@immutable
class _DiskCachedTileImageProvider
    extends ImageProvider<_DiskCachedTileImageProvider> {
  final CampusDiskTileProvider provider;
  final CampusMapLayerType layer;
  final String namespace;
  final String templateKey;
  final int z;
  final int x;
  final int y;

  const _DiskCachedTileImageProvider({
    required this.provider,
    required this.layer,
    required this.namespace,
    required this.templateKey,
    required this.z,
    required this.x,
    required this.y,
  });

  @override
  Future<_DiskCachedTileImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) {
    return SynchronousFuture<_DiskCachedTileImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _DiskCachedTileImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
      informationCollector: () sync* {
        yield DiagnosticsProperty<ImageProvider>('Image provider', this);
        yield DiagnosticsProperty<String>(
          'Tile',
          '$namespace/$z/$x/$y',
        );
      },
    );
  }

  Future<ui.Codec> _loadAsync(
    _DiskCachedTileImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    final bytes = await key.provider._loadTileBytes(
      targetLayer: key.layer,
      z: key.z,
      x: key.x,
      y: key.y,
    );
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _DiskCachedTileImageProvider &&
        other.layer == layer &&
        other.namespace == namespace &&
        other.templateKey == templateKey &&
        other.z == z &&
        other.x == x &&
        other.y == y;
  }

  @override
  int get hashCode =>
      Object.hash(layer, namespace, templateKey, z, x, y);
}
