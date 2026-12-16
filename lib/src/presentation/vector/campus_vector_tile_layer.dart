import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import '../../models/campus_vector_tile_config.dart';

/// Capa de teselas vectoriales para `FlutterMap` compatible con archivos
/// `.pmtiles` (Cloudflare R2 / S3 / almacenamiento local), endpoints MVT/PBF y
/// manifiestos TileJSON (p. ej. OpenFreeMap).
class CampusVectorTileLayer extends StatefulWidget {
  final CampusVectorTileConfig config;
  final bool isDark;
  final int fileCacheMaximumSizeInBytes;
  final http.Client? httpClient;
  final WidgetBuilder? fallbackBuilder;

  const CampusVectorTileLayer({
    super.key,
    required this.config,
    this.isDark = false,
    this.fileCacheMaximumSizeInBytes = 32 * 1024 * 1024,
    this.httpClient,
    this.fallbackBuilder,
  });

  @override
  State<CampusVectorTileLayer> createState() => _CampusVectorTileLayerState();
}

class _CampusVectorTileLayerState extends State<CampusVectorTileLayer> {
  Future<VectorTileProvider?>? _providerFuture;
  late vtr.Theme _vectorTheme;
  late http.Client _httpClient;
  late bool _ownsHttpClient;

  @override
  void initState() {
    super.initState();
    _ownsHttpClient = widget.httpClient == null;
    _httpClient = widget.httpClient ?? http.Client();
    _vectorTheme = _buildVectorTheme();
    _initProvider();
  }

  @override
  void didUpdateWidget(covariant CampusVectorTileLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.httpClient != oldWidget.httpClient) {
      if (_ownsHttpClient) {
        _httpClient.close();
      }
      _ownsHttpClient = widget.httpClient == null;
      _httpClient = widget.httpClient ?? http.Client();
    }
    if (oldWidget.config != widget.config || oldWidget.isDark != widget.isDark) {
      _vectorTheme = _buildVectorTheme();
    }
    if (oldWidget.config != widget.config ||
        widget.httpClient != oldWidget.httpClient) {
      _initProvider();
    }
  }

  @override
  void dispose() {
    if (_ownsHttpClient) {
      _httpClient.close();
    }
    super.dispose();
  }

  void _initProvider() {
    if (kIsWeb) {
      _providerFuture = Future<VectorTileProvider?>.value(null);
      return;
    }
    if (widget.config.isPmtiles) {
      _providerFuture = PmTilesVectorTileProvider.fromSource(
        widget.config.pmtilesSource!,
      ).then<VectorTileProvider?>((p) => p).catchError((_) => null);
    } else if (widget.config.isNetworkMvt) {
      _providerFuture = Future<VectorTileProvider?>.value(
        NetworkVectorTileProvider(
          urlTemplate: widget.config.urlTemplate!,
          httpHeaders:
              widget.config.headers.isEmpty ? null : widget.config.headers,
          maximumZoom: widget.config.maximumZoom,
        ),
      );
    } else if (widget.config.isTileJson) {
      _providerFuture = _resolveTileJsonProvider();
    } else {
      _providerFuture = Future<VectorTileProvider?>.value(null);
    }
  }

  Future<VectorTileProvider?> _resolveTileJsonProvider() async {
    try {
      final uri = Uri.parse(widget.config.tileJsonUrl!);
      final response = await _httpClient
          .get(uri, headers: widget.config.headers)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final tiles = decoded['tiles'];
      if (tiles is! List || tiles.isEmpty || tiles.first is! String) {
        return null;
      }
      final tileUrl = tiles.first as String;
      final maxZoom =
          (decoded['maxzoom'] as num?)?.toInt() ?? widget.config.maximumZoom;
      return NetworkVectorTileProvider(
        urlTemplate: tileUrl,
        httpHeaders:
            widget.config.headers.isEmpty ? null : widget.config.headers,
        maximumZoom: maxZoom,
      );
    } catch (_) {
      return null;
    }
  }

  vtr.Theme _buildVectorTheme() {
    final styleMap = widget.isDark
        ? (widget.config.darkStyleJson ??
            CampusVectorMapStyles.dark(sourceName: widget.config.sourceName))
        : (widget.config.lightStyleJson ??
            CampusVectorMapStyles.light(sourceName: widget.config.sourceName));

    return vtr.ThemeReader().read(styleMap);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<VectorTileProvider?>(
      future: _providerFuture,
      builder: (context, snapshot) {
        final provider = snapshot.data;
        if (provider == null) {
          return widget.fallbackBuilder?.call(context) ??
              const SizedBox.shrink();
        }

        return VectorTileLayer(
          theme: _vectorTheme,
          tileProviders: TileProviders({
            widget.config.sourceName: provider,
          }),
          maximumZoom: 20.0,
          fileCacheMaximumSizeInBytes: widget.fileCacheMaximumSizeInBytes,
        );
      },
    );
  }
}
