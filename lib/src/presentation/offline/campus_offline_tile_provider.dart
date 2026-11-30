import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../core/offline/offline_tile_package.dart';
import '../../core/offline/tile_coordinates.dart';

/// Proveedor de teselas desde assets empaquetados para modo offline.
///
/// Cuando [fallbackToTransparent] es `true`, cualquier tesela ausente en el
/// [AssetBundle] devuelve silenciosamente una imagen transparente en lugar de
/// emitir errores asíncronos de `AssetImage`.
class CampusOfflineTileProvider extends TileProvider {
  final OfflineTilePackage? package;
  final String assetPathPrefix;
  final bool fallbackToTransparent;
  final AssetBundle? bundle;
  final ImageProvider Function(TileCoordinates coordinates, TileLayer options)?
      customLoader;

  Future<Set<String>?>? _manifestAssetsFuture;
  Set<String>? _resolvedManifestAssets;

  CampusOfflineTileProvider({
    this.package,
    this.assetPathPrefix = 'assets/tiles',
    this.fallbackToTransparent = true,
    this.bundle,
    this.customLoader,
    super.headers,
  });

  Future<Set<String>?> _resolveAvailableAssets() {
    return _manifestAssetsFuture ??= _loadManifestAssets();
  }

  Future<Set<String>?> _loadManifestAssets() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(
        bundle ?? rootBundle,
      );
      final assets = manifest.listAssets().toSet();
      _resolvedManifestAssets = assets;
      return assets;
    } catch (_) {
      return null;
    }
  }

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    if (customLoader != null) {
      return customLoader!(coordinates, options);
    }

    final tile = TileIndex(
      z: coordinates.z,
      x: coordinates.x,
      y: coordinates.y,
    );

    if (package != null && !package!.containsTile(tile)) {
      return MemoryImage(TileProvider.transparentImage);
    }

    final path =
        '$assetPathPrefix/${coordinates.z}/${coordinates.x}/${coordinates.y}.png';

    if (fallbackToTransparent &&
        _resolvedManifestAssets != null &&
        !_resolvedManifestAssets!.contains(path)) {
      return MemoryImage(TileProvider.transparentImage);
    }

    return _SafeAssetTileImageProvider(
      assetPath: path,
      bundle: bundle ?? rootBundle,
      fallbackToTransparent: fallbackToTransparent,
      availableAssetsResolver: _resolveAvailableAssets,
    );
  }
}

@immutable
class _SafeAssetTileImageProvider
    extends ImageProvider<_SafeAssetTileImageProvider> {
  final String assetPath;
  final AssetBundle bundle;
  final bool fallbackToTransparent;
  final Future<Set<String>?> Function() availableAssetsResolver;

  const _SafeAssetTileImageProvider({
    required this.assetPath,
    required this.bundle,
    required this.fallbackToTransparent,
    required this.availableAssetsResolver,
  });

  @override
  Future<_SafeAssetTileImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) {
    return SynchronousFuture<_SafeAssetTileImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _SafeAssetTileImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
      informationCollector: () sync* {
        yield DiagnosticsProperty<ImageProvider>('Image provider', this);
        yield DiagnosticsProperty<String>('Asset', assetPath);
      },
    );
  }

  Future<ui.Codec> _loadAsync(
    _SafeAssetTileImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    try {
      final available = await key.availableAssetsResolver();
      if (available != null && !available.contains(key.assetPath)) {
        if (!key.fallbackToTransparent) {
          throw FlutterError('Offline tile asset not found: ${key.assetPath}');
        }
        final buffer = await ui.ImmutableBuffer.fromUint8List(
          TileProvider.transparentImage,
        );
        return await decode(buffer);
      }

      final data = await key.bundle.load(key.assetPath);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      return await decode(buffer);
    } catch (_) {
      if (!key.fallbackToTransparent) {
        rethrow;
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        TileProvider.transparentImage,
      );
      return decode(buffer);
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _SafeAssetTileImageProvider &&
        other.assetPath == assetPath &&
        other.fallbackToTransparent == fallbackToTransparent &&
        other.bundle == bundle;
  }

  @override
  int get hashCode => Object.hash(assetPath, fallbackToTransparent, bundle);
}
