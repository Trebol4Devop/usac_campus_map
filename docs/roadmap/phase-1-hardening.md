# Fase 1: Blindaje Legal de Teselas y Corrección de Bugs Críticos

Este documento registra los cambios técnicos implementados en la **Fase 1** sobre `usac_campus_map`, las decisiones de diseño adoptadas y el impacto en la API pública para desarrolladores que consuman o mantengan la librería.

---

## 1. Resumen de Cambios de Arquitectura y API

### 1.1 Nuevo sistema configurable de fuentes de teselas (`CampusTileSourcesConfig`)
* **Archivo creado:** `lib/src/models/campus_tile_config.dart` (exportado en `lib/usac_campus_map.dart`).
* **Modelos introducidos:**
  * `CampusTileLayerConfig`: encapsula `urlTemplate`, `overlayUrlTemplate` (útil para etiquetas encima de satélite en capa híbrida), `subdomains`, `attribution`, `attributionUrl`, `maxNativeZoom`, `maxZoom`, `allowDiskCache`, `allowBulkPrecache`, `headers` y `userAgentPackageName`.
  * `CampusTileSourcesConfig`: agrupa configuraciones por capa (`hybrid`, `satellite`, `streets`) más `offlineAttribution` y `offlineAttributionUrl`. Incluye factories listos para usar:
    * `CampusTileSourcesConfig.developmentDefaults()`
    * `CampusTileSourcesConfig.mapTiler(...)`
    * `CampusTileSourcesConfig.mapbox(...)`
    * `CampusTileSourcesConfig.stadiaMaps(...)`
    * `CampusTileSourcesConfig.selfHosted(...)`
  * `TilePrecachePolicyException`: excepción explícita lanzada por `CampusDiskTileProvider.precacheArea` cuando se intenta descargar en lote una capa con `allowBulkPrecache == false`.

### 1.2 Eliminación de Google Maps no autorizado y política de caché
* **Archivo modificado:** `lib/src/presentation/offline/campus_disk_tile_provider.dart`.
* Se eliminaron todas las URLs `https://mt{s}.google.com/vt/lyrs=...`.
* `CampusDiskTileProvider` ahora resuelve URL, subdominios (manejando listas vacías sin error de módulo cero), cabeceras personalizadas, namespace separado para capas overlay (`<layer>_overlay`) y respeto estricto de `allowDiskCache` y `allowBulkPrecache`.
* `UsacMapTheme` (`lib/src/presentation/themes/usac_map_theme.dart`) incorpora el campo opcional `tileSources` (compatible con `const UsacMapTheme(...)`).
* `UsacCampusMapController` (`lib/src/controllers/usac_campus_map_controller.dart`) acepta `tileSources` opcional, expone `setTileSources(...)`, `canPrecacheLayer(...)`, `diskOverlayTileProviderForLayer(...)` y bloquea `precacheUsacCampusLayer()` si la política de la capa no lo autoriza.

### 1.3 Atribución legal visible en el visor
* **Archivo modificado:** `lib/src/presentation/widgets/map_view.dart`.
* `UsacCampusMap` agrega el callback opcional `onAttributionTap` (`ValueChanged<String>?`) y muestra de forma permanente la atribución compacta de la capa activa (incluido el modo `offline`) sin traslaparse con los paneles inferiores ni con el selector de pisos en pantallas de 360 px.
* Al tocar el chip de atribución se abre un diálogo con el texto completo y acceso al enlace legal si existe `attributionUrl`.

---

## 2. Registro de Bugs Corregidos (Antes vs. Después)

| ID | Archivo | Problema original | Solución en Fase 1 |
| :---: | :--- | :--- | :--- |
| **BUG-01** | `campus_disk_tile_provider.dart` | URLs privadas de Google Maps con descarga masiva en disco. | Eliminadas por completo; reemplazadas por `CampusTileSourcesConfig`, bloqueo de precacheo masivo salvo autorización explícita (`allowBulkPrecache: true`), soporte seguro para Web (sin invocar `dart:io` ni cabeceras `User-Agent` bloqueadas por CORS) y resolución correcta de `configOverride.userAgentPackageName`. |
| **BUG-02** | `campus_offline_tile_provider.dart` | `try { return AssetImage(...); } catch (_) {}` no capturaba fallos asíncronos cuando faltaba `assets/tiles/`, generando decenas de excepciones `Asset not found` en consola. | `_SafeAssetTileImageProvider` verifica primero `AssetManifest` y carga desde `AssetBundle` dentro de `_loadAsync`, recurriendo limpiamente a `TileProvider.transparentImage` si `fallbackToTransparent` está activo (eliminando los errores 404 repetidos en Flutter Web). |
| **BUG-03** | `map_view.dart` | `_buildTopFloatingBar()` llamaba `_controller.search(...)` dentro de `build()`, provocando `notifyListeners()` durante el render. | Búsqueda movida a `TextField.onChanged` con debounce de 150 ms y lectura pasiva de `_controller.searchResults` en `build()`; se añadió `controller.clearSearch()`. |
| **BUG-04** | `map_view.dart` | `_startLocationTracking()` no capturaba `MissingPluginException` ni errores del stream de `geolocator` (crash en Linux desktop). | Todo el flujo de inicialización y stream quedó protegido con `try/catch`, chequeos de `mounted` y `onError` en la suscripción. |
| **BUG-05** | `realtime_navigation_engine.dart` / `map_view.dart` | `remainingDurationSeconds` dividía siempre entre `1.2 m/s`, ignorando `NavigationMode.vehicle` y la velocidad (`speed`) del GPS. | Se agregó cálculo de velocidad efectiva por `NavigationMode` (vehículo vs peatonal/accesible) combinado con `speed` válido reportado por `geolocator`. |
| **BUG-06** | `realtime_navigation_engine.dart` | Cada lectura fuera de ruta disparaba `onDeviationDetected` sin cooldown, y si el callback llamaba sincrónicamente a `updateRoute(newRoute)`, se emitía un estado con la ruta anterior. | Se añadieron `rerouteCooldown` (default 6 s), `consecutiveDeviationsBeforeReroute` y actualización de referencia a `_activeRoute` cuando `onDeviationDetected` reemplaza la ruta. |
| **BUG-07** | `campus_community_repository.dart` / `community_reviews_view.dart` | `toggleLikeReview` incrementaba `likesCount` infinitamente sin registrar si el usuario ya había dado "me gusta". | Se añadió registro de likes por sesión (`isReviewLiked`), decremento al volver a tocar y feedback visual de estado activo en el botón. |
| **BUG-08** | `campus_data_repository.dart` / `usac_campus_map_controller.dart` / `poi_detail_sheet.dart` / `map_view.dart` | El modo `NavigationMode.covered` se ofrecía sin saber que el grafo empaquetado tiene 0 aristas `'covered'`. | Se expuso `hasCoveredPaths` en repositorio y controlador, y se conectó en `PoiDetailSheet` y `UsacCampusMap` para deshabilitar e informar cuando no hay tramos techados. |

---

## 3. Compatibilidad hacia Atrás (Zero Breaking Changes)

* Todos los parámetros nuevos en `UsacMapTheme`, `UsacCampusMapController`, `UsacCampusMap`, `CampusDiskTileProvider` y `RealtimeNavigationEngine` son **opcionales con valores por defecto compatibles**.
* Los textos clave de la interfaz (`Guardar campus en caché`, `Limpiar caché`, `Capas del mapa`, `Híbrido`, `Satélite`, `Calles`, `Offline`) se conservan intactos.

---

## 4. Checklist de Verificación

- [x] Documentación estructurada creada en `docs/`.
- [x] `CampusTileSourcesConfig` y `TilePrecachePolicyException` implementados y exportados.
- [x] Cero ocurrencias de `google.com` en `lib/` y `example/lib/`.
- [x] Todos los bugs críticos (`BUG-01` a `BUG-08`) corregidos y verificados en VM y Web.
- [x] Suite completa de tests ampliada y aprobada (`flutter test`: 66 tests aprobados).
- [x] Análisis estático sin errores ni warnings (`flutter analyze --no-fatal-infos`: 0 errores, 0 warnings; solo los 16 avisos `info` preexistentes del SDK 3.50 sobre `package:flutter/material.dart`).
