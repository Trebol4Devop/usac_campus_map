import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'campus_data_repository.dart';

/// Descriptor de un archivo individual dentro del manifiesto OTA.
@immutable
class CampusOtaFileEntry {
  final String url;
  final String? sha256;

  const CampusOtaFileEntry({
    required this.url,
    this.sha256,
  });

  factory CampusOtaFileEntry.fromJson(Map<String, dynamic> json) {
    return CampusOtaFileEntry(
      url: json['url'] as String,
      sha256: json['sha256'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'url': url,
        if (sha256 != null) 'sha256': sha256,
      };
}

/// Manifiesto versionado de actualización OTA para los activos cartográficos.
@immutable
class CampusOtaManifest {
  final String version;
  final CampusOtaFileEntry boundary;
  final CampusOtaFileEntry buildings;
  final CampusOtaFileEntry graph;
  final CampusOtaFileEntry pois;

  const CampusOtaManifest({
    required this.version,
    required this.boundary,
    required this.buildings,
    required this.graph,
    required this.pois,
  });

  factory CampusOtaManifest.fromJson(Map<String, dynamic> json) {
    return CampusOtaManifest(
      version: json['version'] as String,
      boundary: CampusOtaFileEntry.fromJson(
        json['boundary'] as Map<String, dynamic>,
      ),
      buildings: CampusOtaFileEntry.fromJson(
        json['buildings'] as Map<String, dynamic>,
      ),
      graph: CampusOtaFileEntry.fromJson(
        json['graph'] as Map<String, dynamic>,
      ),
      pois: CampusOtaFileEntry.fromJson(
        json['pois'] as Map<String, dynamic>,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'boundary': boundary.toJson(),
        'buildings': buildings.toJson(),
        'graph': graph.toJson(),
        'pois': pois.toJson(),
      };
}

/// Resultado de una operación de sincronización OTA.
@immutable
class CampusOtaUpdateResult {
  final bool updated;
  final String? fromVersion;
  final String? toVersion;
  final String? errorMessage;

  const CampusOtaUpdateResult({
    required this.updated,
    this.fromVersion,
    this.toVersion,
    this.errorMessage,
  });

  bool get hasError => errorMessage != null;
}

/// Servicio real de actualización OTA para GeoJSON, grafo peatonal/vial y POIs
/// con verificación criptográfica SHA-256 y escritura atómica en disco.
class CampusOtaService {
  static const String _boundaryFileName = 'usac_boundary.geojson';
  static const String _buildingsFileName = 'usac_buildings.geojson';
  static const String _graphFileName = 'campus_graph.json';
  static const String _poisFileName = 'usac_pois_and_indoors.json';
  static const String _manifestFileName = 'manifest.json';

  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final Future<Directory> Function()? _baseDirectoryResolver;
  final Duration timeout;

  Future<Directory>? _cachedBaseDirFuture;

  CampusOtaService({
    http.Client? httpClient,
    Future<Directory> Function()? baseDirectoryResolver,
    this.timeout = const Duration(seconds: 12),
  })  : _httpClient = httpClient ?? http.Client(),
        _ownsHttpClient = httpClient == null,
        _baseDirectoryResolver = baseDirectoryResolver;

  bool get _diskSupported => !kIsWeb || _baseDirectoryResolver != null;

  Future<Directory> _resolveBaseDirectory() {
    return _cachedBaseDirFuture ??= _getOrFallbackDirectory();
  }

  Future<Directory> _getOrFallbackDirectory() async {
    if (_baseDirectoryResolver != null) {
      return _baseDirectoryResolver();
    }
    try {
      return await getApplicationSupportDirectory();
    } catch (_) {
      return Directory.systemTemp;
    }
  }

  Future<Directory> getOtaCacheDirectory() async {
    final base = await _resolveBaseDirectory();
    return Directory('${base.path}${Platform.pathSeparator}campus_ota_cache');
  }

  Future<File> _cacheFile(String name) async {
    final dir = await getOtaCacheDirectory();
    return File('${dir.path}${Platform.pathSeparator}$name');
  }

  /// Devuelve la versión del dataset actualmente almacenado en caché OTA, o
  /// `null` si aún no existe una descarga previa.
  Future<String?> getCachedVersion() async {
    if (!_diskSupported) return null;
    try {
      final manifestFile = await _cacheFile(_manifestFileName);
      if (!await manifestFile.exists()) return null;
      final decoded =
          jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>;
      return decoded['version'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Indica si los 4 archivos cartográficos OTA existen completos en disco.
  Future<bool> hasCachedDataset() async {
    if (!_diskSupported) return false;
    try {
      final files = await Future.wait([
        _cacheFile(_boundaryFileName),
        _cacheFile(_buildingsFileName),
        _cacheFile(_graphFileName),
        _cacheFile(_poisFileName),
      ]);
      for (final f in files) {
        if (!await f.exists() || await f.length() == 0) {
          return false;
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Consulta [manifestUri], compara versión con la caché local y, si hay una
  /// versión nueva, descarga los 4 archivos verificando su digest SHA-256 antes
  /// de promoverlos atómicamente a la caché activa.
  Future<CampusOtaUpdateResult> checkAndDownloadUpdate({
    required Uri manifestUri,
    Map<String, String> headers = const {},
  }) async {
    if (!_diskSupported) {
      return const CampusOtaUpdateResult(
        updated: false,
        errorMessage:
            'El caché OTA en disco no está disponible en plataforma Web.',
      );
    }
    final previousVersion = await getCachedVersion();
    try {
      final manifestResponse = await _httpClient
          .get(manifestUri, headers: headers)
          .timeout(timeout);
      if (manifestResponse.statusCode != 200 ||
          manifestResponse.body.isEmpty) {
        return CampusOtaUpdateResult(
          updated: false,
          fromVersion: previousVersion,
          errorMessage:
              'Error HTTP ${manifestResponse.statusCode} al descargar manifiesto OTA.',
        );
      }

      final manifestJson =
          jsonDecode(manifestResponse.body) as Map<String, dynamic>;
      final manifest = CampusOtaManifest.fromJson(manifestJson);

      if (previousVersion == manifest.version && await hasCachedDataset()) {
        return CampusOtaUpdateResult(
          updated: false,
          fromVersion: previousVersion,
          toVersion: manifest.version,
        );
      }

      final entries = <(String, CampusOtaFileEntry)>[
        (_boundaryFileName, manifest.boundary),
        (_buildingsFileName, manifest.buildings),
        (_graphFileName, manifest.graph),
        (_poisFileName, manifest.pois),
      ];

      final downloaded = <String, Uint8List>{};
      for (final (fileName, entry) in entries) {
        final resp = await _httpClient
            .get(Uri.parse(entry.url), headers: headers)
            .timeout(timeout);
        if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
          return CampusOtaUpdateResult(
            updated: false,
            fromVersion: previousVersion,
            errorMessage:
                'Fallo al descargar $fileName (HTTP ${resp.statusCode}).',
          );
        }
        final bytes = resp.bodyBytes;
        if (entry.sha256 != null && entry.sha256!.trim().isNotEmpty) {
          final actualDigest = sha256.convert(bytes).toString().toLowerCase();
          final expectedDigest = entry.sha256!.trim().toLowerCase();
          if (actualDigest != expectedDigest) {
            return CampusOtaUpdateResult(
              updated: false,
              fromVersion: previousVersion,
              errorMessage:
                  'Checksum SHA-256 inválido para $fileName.',
            );
          }
        }
        downloaded[fileName] = bytes;
      }

      final dir = await getOtaCacheDirectory();
      await dir.create(recursive: true);

      // Escritura atómica mediante archivos temporales para no corromper la caché
      for (final entry in downloaded.entries) {
        final target = File('${dir.path}${Platform.pathSeparator}${entry.key}');
        final tmp = File('${target.path}.tmp');
        await tmp.writeAsBytes(entry.value, flush: true);
        await tmp.rename(target.path);
      }

      final manifestTarget =
          File('${dir.path}${Platform.pathSeparator}$_manifestFileName');
      final manifestTmp = File('${manifestTarget.path}.tmp');
      await manifestTmp.writeAsString(
        jsonEncode(manifest.toJson()),
        flush: true,
      );
      await manifestTmp.rename(manifestTarget.path);

      return CampusOtaUpdateResult(
        updated: true,
        fromVersion: previousVersion,
        toVersion: manifest.version,
      );
    } catch (e) {
      return CampusOtaUpdateResult(
        updated: false,
        fromVersion: previousVersion,
        errorMessage: e.toString(),
      );
    }
  }

  /// Carga el dataset guardado en caché OTA dentro de [repository] usando
  /// decodificación en background cuando [useIsolate] es `true`.
  Future<bool> loadCachedDatasetInto(
    CampusDataRepository repository, {
    bool useIsolate = true,
  }) async {
    if (!await hasCachedDataset()) return false;
    try {
      final files = await Future.wait([
        _cacheFile(_boundaryFileName),
        _cacheFile(_buildingsFileName),
        _cacheFile(_graphFileName),
        _cacheFile(_poisFileName),
      ]);
      final contents = await Future.wait(files.map((f) => f.readAsString()));
      await repository.loadFromJsonStringsAsync(
        boundaryStr: contents[0],
        buildingsStr: contents[1],
        graphStr: contents[2],
        poisStr: contents[3],
        useIsolate: useIsolate,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearOtaCache() async {
    if (!_diskSupported) return;
    try {
      final dir = await getOtaCacheDirectory();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }

  void dispose() {
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }
}
