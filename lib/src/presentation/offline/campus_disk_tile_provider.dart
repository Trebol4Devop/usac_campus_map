import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../core/offline/tile_coordinates.dart';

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

  String get urlTemplate {
    switch (this) {
      case CampusMapLayerType.hybrid:
        return 'https://mt{s}.google.com/vt/lyrs=y&x={x}&y={y}&z={z}';
      case CampusMapLayerType.satellite:
        return 'https://mt{s}.google.com/vt/lyrs=s&x={x}&y={y}&z={z}';
      case CampusMapLayerType.streets:
        return 'https://mt{s}.google.com/vt/lyrs=m&x={x}&y={y}&z={z}';
      case CampusMapLayerType.offline:
        return '';
    }
  }

  bool get isSatelliteBased =>
      this == CampusMapLayerType.hybrid ||
      this == CampusMapLayerType.satellite;
}

/// Proveedor de teselas con estrategia cache-first persistente en disco.
///
/// Organiza las teselas en `<baseDir>/map_tiles_cache/<layer>/<z>/<x>/<y>.tile`
/// y maneja fallos de red silenciosamente devolviendo una tesela transparente
/// para evitar errores o bloqueos sin conexión.
class CampusDiskTileProvider extends TileProvider {
  static const List<String> defaultSubdomains = ['0', '1', '2'];
  static const String defaultUserAgent = 'edu.usac.campus_map';
  static const Duration _requestTimeout = Duration(seconds: 8);

  final CampusMapLayerType layer;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final Future<Directory> Function()? _baseDirectoryResolver;

  Future<Directory>? _cachedBaseDirFuture;

  CampusDiskTileProvider({
    required this.layer,
    http.Client? httpClient,
    Future<Directory> Function()? baseDirectoryResolver,
    super.headers,
  })  : _httpClient = httpClient ?? http.Client(),
        _ownsHttpClient = httpClient == null,
        _baseDirectoryResolver = baseDirectoryResolver;

  Future<Directory> _resolveBaseDirectory() {
    return _cachedBaseDirFuture ??= _getOrFallbackDirectory();
  }

  Future<Directory> _getOrFallbackDirectory() async {
    if (_baseDirectoryResolver != null) {
      return _baseDirectoryResolver!();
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

  Future<File> _tileFileFor(CampusMapLayerType targetLayer, int z, int x, int y) async {
    final root = await getCacheRootDirectory();
    final sep = Platform.pathSeparator;
    return File('${root.path}$sep${targetLayer.id}$sep$z$sep$x$sep$y.tile');
  }

  String _buildTileUrl(CampusMapLayerType targetLayer, int z, int x, int y) {
    const subdomains = defaultSubdomains;
    final sub = subdomains[(x + y).abs() % subdomains.length];
    return targetLayer.urlTemplate
        .replaceAll('{s}', sub)
        .replaceAll('{x}', '$x')
        .replaceAll('{y}', '$y')
        .replaceAll('{z}', '$z');
  }

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return _DiskCachedTileImageProvider(
      provider: this,
      layer: layer,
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
    final file = await _tileFileFor(targetLayer, z, x, y);

    // 1. Estrategia cache-first: leer desde disco sin requerir internet.
    try {
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) {
          return bytes;
        }
      }
    } catch (_) {
      // Continuar hacia descarga o fallback silencioso.
    }

    if (targetLayer == CampusMapLayerType.offline) {
      return TileProvider.transparentImage;
    }

    // 2. Si no existe en disco, descargar y guardar.
    try {
      final url = _buildTileUrl(targetLayer, z, x, y);
      final response = await _httpClient
          .get(
            Uri.parse(url),
            headers: {
              'User-Agent': defaultUserAgent,
              ...headers,
            },
          )
          .timeout(_requestTimeout);

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final bytes = response.bodyBytes;
        try {
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes, flush: false);
        } catch (_) {
          // Si falla la escritura en disco, igual mostramos la imagen en memoria.
        }
        return bytes;
      }
    } catch (_) {
      // Sin conexión o timeout: fallo silencioso sin crashear el mapa.
    }

    return TileProvider.transparentImage;
  }

  /// Descarga en lotes controlados todas las teselas de [targetLayer] dentro
  /// del perímetro del Campus Central USAC para los niveles de zoom [minZoom]..[maxZoom].
  Future<void> precacheArea({
    required CampusMapLayerType targetLayer,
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

    Future<void> worker() async {
      while (true) {
        if (cursor >= tiles.length) break;
        final tile = tiles[cursor++];

        try {
          final file = await _tileFileFor(targetLayer, tile.z, tile.x, tile.y);
          final alreadyCached =
              await file.exists() && (await file.length()) > 0;
          if (!alreadyCached) {
            final url = _buildTileUrl(targetLayer, tile.z, tile.x, tile.y);
            final response = await _httpClient
                .get(
                  Uri.parse(url),
                  headers: {
                    'User-Agent': defaultUserAgent,
                    ...headers,
                  },
                )
                .timeout(_requestTimeout);

            if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
              await file.parent.create(recursive: true);
              await file.writeAsBytes(response.bodyBytes, flush: false);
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
    try {
      final root = await getCacheRootDirectory();
      if (await root.exists()) {
        await root.delete(recursive: true);
      }
    } catch (_) {}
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
  final int z;
  final int x;
  final int y;

  const _DiskCachedTileImageProvider({
    required this.provider,
    required this.layer,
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
          '${layer.id}/$z/$x/$y',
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
        other.z == z &&
        other.x == x &&
        other.y == y;
  }

  @override
  int get hashCode => Object.hash(layer, z, x, y);
}
