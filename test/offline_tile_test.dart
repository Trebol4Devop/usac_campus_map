import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:usac_campus_map/usac_campus_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TileCoordinates and Slippy Map calculations', () {
    test('Converts USAC central coordinates to slippy map tile index at zoom 16', () {
      final tile = TileIndex.fromLatLng(
        latitude: 14.5865,
        longitude: -90.5512,
        zoom: 16,
      );

      expect(tile.z, equals(16));
      expect(tile.x, isPositive);
      expect(tile.y, isPositive);
    });

    test('Converts tile index back to LatLng coordinates with acceptable precision', () {
      const originalLat = 14.5865;
      const originalLng = -90.5512;
      const zoom = 16;

      final tile = TileIndex.fromLatLng(
        latitude: originalLat,
        longitude: originalLng,
        zoom: zoom,
      );

      final reconstructed = TileIndex.toLatLng(tile);
      expect((reconstructed.latitude - originalLat).abs(), lessThan(0.01));
      expect((reconstructed.longitude - originalLng).abs(), lessThan(0.01));
    });

    test('Retrieves correct range of tiles in campus bounding box', () {
      final tiles = TileIndex.getTilesInBounds(
        minLat: 14.5850,
        minLng: -90.5530,
        maxLat: 14.5880,
        maxLng: -90.5490,
        zoom: 16,
      );

      expect(tiles.isNotEmpty, isTrue);
      for (final t in tiles) {
        expect(t.z, equals(16));
      }
    });

    test('TileIndex equality and string representation', () {
      const t1 = TileIndex(z: 15, x: 100, y: 200);
      const t2 = TileIndex(z: 15, x: 100, y: 200);
      const t3 = TileIndex(z: 15, x: 101, y: 200);

      expect(t1, equals(t2));
      expect(t1.hashCode, equals(t2.hashCode));
      expect(t1, isNot(equals(t3)));
      expect(t1.toString(), contains('TileIndex(z: 15, x: 100, y: 200)'));
    });
  });

  group('OfflineTilePackage metadata and bounds verification', () {
    test('Default USAC campus package contains expected bounding box and zoom limits', () {
      final package = OfflineTilePackage.usacCampusDefault();

      expect(package.id, equals('usac-campus-central-offline'));
      expect(package.minZoom, equals(14));
      expect(package.maxZoom, equals(18));
      expect(package.totalTiles, isPositive);
      expect(package.sizeBytes, isPositive);
      expect(package.containsCoordinate(14.5865, -90.5512), isTrue);
      expect(package.containsCoordinate(0.0, 0.0), isFalse);
    });

    test('Package verifies tile containment correctly', () {
      final package = OfflineTilePackage.usacCampusDefault();
      final insideTile = TileIndex.fromLatLng(
        latitude: 14.5865,
        longitude: -90.5512,
        zoom: 16,
      );
      const outsideTile = TileIndex(z: 16, x: 0, y: 0);

      expect(package.containsTile(insideTile), isTrue);
      expect(package.containsTile(outsideTile), isFalse);
    });

    test('Serialization to and from JSON', () {
      final original = OfflineTilePackage.usacCampusDefault();
      final json = original.toJson();
      final recovered = OfflineTilePackage.fromJson(json);

      expect(recovered.id, equals(original.id));
      expect(recovered.name, equals(original.name));
      expect(recovered.minZoom, equals(original.minZoom));
      expect(recovered.maxZoom, equals(original.maxZoom));
      expect(recovered.totalTiles, equals(original.totalTiles));
    });
  });

  group('CampusOfflineTileProvider', () {
    test('Provides memory transparent image when tile is outside package boundaries', () {
      final package = OfflineTilePackage.usacCampusDefault();
      final provider = CampusOfflineTileProvider(package: package);

      const outOfBoundsCoords = TileCoordinates(0, 0, 16);
      final options = TileLayer();

      final image = provider.getImage(outOfBoundsCoords, options);
      expect(image, isA<MemoryImage>());
    });

    test('Uses custom loader if provided', () {
      var customLoaderCalled = false;
      final provider = CampusOfflineTileProvider(
        customLoader: (coordinates, options) {
          customLoaderCalled = true;
          return MemoryImage(TileProvider.transparentImage);
        },
      );

      provider.getImage(const TileCoordinates(10, 10, 15), TileLayer());
      expect(customLoaderCalled, isTrue);
    });

    test('Falls back silently to transparent image when asset tile is missing',
        () async {
      final provider = CampusOfflineTileProvider(
        assetPathPrefix: 'assets/non_existent_tiles',
        fallbackToTransparent: true,
      );

      final imageProvider =
          provider.getImage(const TileCoordinates(10, 10, 15), TileLayer());
      final stream = imageProvider.resolve(ImageConfiguration.empty);
      final completer = Completer<ImageInfo>();
      late ImageStreamListener listener;
      listener = ImageStreamListener(
        (info, _) {
          if (!completer.isCompleted) {
            completer.complete(info);
          }
        },
        onError: (err, st) {
          if (!completer.isCompleted) {
            completer.completeError(err, st);
          }
        },
      );
      stream.addListener(listener);
      final info = await completer.future;
      stream.removeListener(listener);
      expect(info.image.width, greaterThan(0));
      info.dispose();
    });

    test('skips missing assets via AssetManifest without repeated bundle loads',
        () async {
      final manifestBytes = const StandardMessageCodec().encodeMessage(
        <String, Object>{'assets/tiles/15/10/11.png': <Object>[]},
      )!;
      final fakeBundle = _CountingManifestAssetBundle(
        manifestBytes: manifestBytes,
        tileBytes: ByteData.sublistView(TileProvider.transparentImage),
      );
      final provider = CampusOfflineTileProvider(
        assetPathPrefix: 'assets/tiles',
        fallbackToTransparent: true,
        bundle: fakeBundle,
      );

      Future<ImageInfo> resolveOnce() async {
        final imageProvider =
            provider.getImage(const TileCoordinates(10, 10, 15), TileLayer());
        final stream = imageProvider.resolve(ImageConfiguration.empty);
        final completer = Completer<ImageInfo>();
        late ImageStreamListener listener;
        listener = ImageStreamListener(
          (info, _) {
            if (!completer.isCompleted) completer.complete(info);
          },
          onError: (err, st) {
            if (!completer.isCompleted) completer.completeError(err, st);
          },
        );
        stream.addListener(listener);
        final info = await completer.future;
        stream.removeListener(listener);
        return info;
      }

      final first = await resolveOnce();
      expect(first.image.width, greaterThan(0));
      first.dispose();

      // Second request hits synchronous MemoryImage after manifest is cached
      final secondImg =
          provider.getImage(const TileCoordinates(12, 10, 15), TileLayer());
      expect(secondImg, isA<MemoryImage>());

      final second = await resolveOnce();
      expect(second.image.width, greaterThan(0));
      second.dispose();

      expect(fakeBundle.tileLoadCalls, equals(0));
    });
  });

  group('CampusTileSourcesConfig commercial & legal policies', () {
    test('Default sources contain no unauthorized Google endpoints and forbid bulk precache',
        () {
      const defaults = CampusTileSourcesConfig.defaultDevSources;
      for (final layer in CampusMapLayerType.values) {
        expect(layer.urlTemplate.contains('google.com'), isFalse);
        final cfg = defaults.configFor(layer);
        expect(cfg?.urlTemplate.contains('google.com') ?? false, isFalse);
        expect(
          cfg?.overlayUrlTemplate?.contains('google.com') ?? false,
          isFalse,
        );
        expect(defaults.canPrecache(layer), isFalse);
        expect(defaults.attributionFor(layer), isNotEmpty);
      }
    });

    test('Presets configure commercial providers and attributions properly', () {
      final maptiler = CampusTileSourcesConfig.mapTiler(apiKey: 'mt_key');
      expect(maptiler.streets?.urlTemplate, contains('api.maptiler.com'));
      expect(maptiler.streets?.urlTemplate, contains('key=mt_key'));
      expect(maptiler.attributionFor(CampusMapLayerType.hybrid),
          contains('MapTiler'));
      expect(maptiler.canPrecache(CampusMapLayerType.streets), isFalse);

      final mapbox = CampusTileSourcesConfig.mapbox(accessToken: 'mb_tok');
      expect(mapbox.satellite?.urlTemplate, contains('api.mapbox.com'));
      expect(mapbox.satellite?.urlTemplate, contains('access_token=mb_tok'));
      expect(mapbox.attributionFor(CampusMapLayerType.satellite),
          contains('Mapbox'));

      final stadia = CampusTileSourcesConfig.stadiaMaps(apiKey: 'st_key');
      expect(stadia.streets?.urlTemplate, contains('tiles.stadiamaps.com'));
      expect(stadia.satellite, isNull);

      final selfHosted = CampusTileSourcesConfig.selfHosted(
        streetsUrlTemplate: 'https://tiles.example.com/{s}/{z}/{y}/{x}.png',
        subdomains: const ['a', 'b'],
        allowBulkPrecache: true,
      );
      expect(selfHosted.canPrecache(CampusMapLayerType.streets), isTrue);
    });

    test('attributionFor respects useVector override for fallback raster mode',
        () {
      final sources = CampusTileSourcesConfig.developmentDefaults(
        vectorConfig: CampusVectorTileConfig.openFreeMap(),
      );

      expect(
        sources.attributionFor(CampusMapLayerType.streets, useVector: true),
        contains('OpenFreeMap'),
      );
      expect(
        sources.attributionFor(CampusMapLayerType.streets, useVector: false),
        equals('© OpenStreetMap contributors'),
      );
      expect(
        sources.attributionUrlFor(CampusMapLayerType.streets, useVector: false),
        equals('https://www.openstreetmap.org/copyright'),
      );
    });
  });

  group('CampusDiskTileProvider persistent cache & offline resilience', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('usac_tile_cache_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('precacheArea rejects bulk download when allowBulkPrecache is false',
        () async {
      var httpCalls = 0;
      final mockClient = MockClient((_) async {
        httpCalls++;
        return http.Response.bytes(TileProvider.transparentImage, 200);
      });

      final provider = CampusDiskTileProvider(
        layer: CampusMapLayerType.streets,
        tileConfig: CampusTileSourcesConfig.defaultDevSources.streets,
        httpClient: mockClient,
        baseDirectoryResolver: () async => tempDir,
      );

      await expectLater(
        () => provider.precacheArea(
          targetLayer: CampusMapLayerType.streets,
          minLat: 14.5860,
          maxLat: 14.5870,
          minLng: -90.5530,
          maxLng: -90.5520,
          minZoom: 15,
          maxZoom: 15,
        ),
        throwsA(isA<TilePrecachePolicyException>()),
      );
      expect(httpCalls, equals(0));
      provider.dispose();
    });

    test('precacheArea downloads missing tiles when allowed, skips cached ones, and tracks size/clear',
        () async {
      var httpCalls = 0;
      final fakePng = TileProvider.transparentImage;
      final requestedUrls = <String>[];
      final mockClient = MockClient((request) async {
        httpCalls++;
        requestedUrls.add(request.url.toString());
        expect(request.headers['User-Agent'], equals('com.usac.commercial'));
        return http.Response.bytes(fakePng, 200);
      });

      final sources = CampusTileSourcesConfig.selfHosted(
        streetsUrlTemplate: 'https://cdn.example.com/{s}/{z}/{y}/{x}.png',
        hybridUrlTemplate: 'https://cdn.example.com/hybrid/{z}/{y}/{x}.jpg',
        subdomains: const ['a', 'b'],
        userAgentPackageName: 'com.usac.commercial',
        allowBulkPrecache: true,
      );

      final provider = CampusDiskTileProvider(
        layer: CampusMapLayerType.hybrid,
        tileConfig: sources.hybrid,
        httpClient: mockClient,
        baseDirectoryResolver: () async => tempDir,
      );

      final progressValues = <double>[];
      await provider.precacheArea(
        targetLayer: CampusMapLayerType.hybrid,
        minLat: 14.5860,
        maxLat: 14.5875,
        minLng: -90.5535,
        maxLng: -90.5515,
        minZoom: 15,
        maxZoom: 16,
        concurrency: 4,
        onProgress: progressValues.add,
      );

      expect(httpCalls, greaterThan(0));
      expect(requestedUrls.first, contains('https://cdn.example.com/hybrid/'));
      expect(progressValues.last, equals(1.0));

      final sizeBytes = await provider.getCacheSizeBytes();
      expect(sizeBytes, equals(httpCalls * fakePng.length));

      // Second precache skips already-cached tiles without network calls.
      final previousCalls = httpCalls;
      await provider.precacheArea(
        targetLayer: CampusMapLayerType.hybrid,
        minLat: 14.5860,
        maxLat: 14.5875,
        minLng: -90.5535,
        maxLng: -90.5515,
        minZoom: 15,
        maxZoom: 16,
      );
      expect(httpCalls, equals(previousCalls));

      await provider.clearCache();
      expect(await provider.getCacheSizeBytes(), equals(0));
      provider.dispose();
    });

    test('handles offline/network errors silently without throwing', () async {
      final failingClient = MockClient((_) async {
        throw const SocketException('No internet');
      });

      final allowedConfig = CampusTileSourcesConfig.selfHosted(
        streetsUrlTemplate: 'https://cdn.example.com/streets/{z}/{x}/{y}.png',
        satelliteUrlTemplate: 'https://cdn.example.com/sat/{z}/{x}/{y}.jpg',
        allowBulkPrecache: true,
      ).satellite;

      final provider = CampusDiskTileProvider(
        layer: CampusMapLayerType.satellite,
        tileConfig: allowedConfig,
        httpClient: failingClient,
        baseDirectoryResolver: () async => tempDir,
      );

      await provider.precacheArea(
        targetLayer: CampusMapLayerType.satellite,
        minLat: 14.5860,
        maxLat: 14.5870,
        minLng: -90.5530,
        maxLng: -90.5520,
        minZoom: 15,
        maxZoom: 15,
      );

      expect(await provider.getCacheSizeBytes(), equals(0));
      provider.dispose();
    });

    test('precacheArea honors configOverride.userAgentPackageName when tileConfig is omitted',
        () async {
      final capturedAgents = <String?>[];
      final mockClient = MockClient((request) async {
        capturedAgents.add(request.headers['User-Agent']);
        return http.Response.bytes(TileProvider.transparentImage, 200);
      });

      final overrideSources = CampusTileSourcesConfig.selfHosted(
        streetsUrlTemplate: 'https://cdn.example.com/streets/{z}/{x}/{y}.png',
        hybridUrlTemplate: 'https://cdn.example.com/hybrid/{z}/{y}/{x}.png',
        userAgentPackageName: 'com.usac.override',
        allowBulkPrecache: true,
      );

      final provider = CampusDiskTileProvider(
        layer: CampusMapLayerType.hybrid,
        httpClient: mockClient,
        baseDirectoryResolver: () async => tempDir,
      );

      await provider.precacheArea(
        targetLayer: CampusMapLayerType.hybrid,
        configOverride: overrideSources.hybrid,
        minLat: 14.5860,
        maxLat: 14.5865,
        minLng: -90.5530,
        maxLng: -90.5525,
        minZoom: 15,
        maxZoom: 15,
      );

      expect(capturedAgents, isNotEmpty);
      expect(capturedAgents, everyElement(equals('com.usac.override')));
      provider.dispose();
    });
  });
}

class _CountingManifestAssetBundle extends CachingAssetBundle {
  final ByteData manifestBytes;
  final ByteData tileBytes;
  int tileLoadCalls = 0;

  _CountingManifestAssetBundle({
    required this.manifestBytes,
    required this.tileBytes,
  });

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return manifestBytes;
    }
    tileLoadCalls++;
    return tileBytes;
  }
}
