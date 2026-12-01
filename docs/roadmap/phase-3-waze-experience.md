# Fase 3: Experiencia Nivel Waze / Google Maps

Este documento detalla la implementación completa de la **Fase 3** sobre `usac_campus_map`, construida con librerías open-source de licencia comercial permisiva (MIT / BSD-3-Clause) y sin simulaciones ni stubs parciales.

---

## 1. Dependencias Open-Source Incorporadas

| Paquete | Versión | Licencia | Propósito |
| :--- | :---: | :---: | :--- |
| `vector_map_tiles` | `^8.0.0` | BSD-3-Clause | Renderizado de teselas vectoriales MVT dentro de `FlutterMap` |
| `vector_tile_renderer` | `^5.2.0` | BSD-3-Clause | Motor de estilos Mapbox/MapLibre JSON (`ThemeReader`) |
| `vector_map_tiles_pmtiles` | `1.5.0` | MIT | Lectura directa de archivos `.pmtiles` (HTTP range requests o disco local) |
| `flutter_compass` | `^0.8.1` | MIT | Lectura del magnetómetro/brújula del dispositivo |
| `crypto` | `^3.0.3` | BSD-3-Clause | Verificación criptográfica SHA-256 en actualizaciones OTA |

---

## 2. Capacidades Implementadas

### 2.1 Teselas Vectoriales y PMTiles
* **Archivos:** `lib/src/models/campus_vector_tile_config.dart`, `lib/src/presentation/vector/campus_vector_tile_layer.dart`.
* `CampusVectorTileConfig` soporta archivos `.pmtiles` (`CampusVectorTileConfig.pmtiles`), endpoints MVT/PBF estándar (`mvtNetwork`) y preset comercial (`mapTiler`).
* `CampusVectorMapStyles.light()` y `.dark()` entregan estilos JSON completos para fondo, parques, agua, edificios, vías y etiquetas legibles al rotar el mapa.
* Integrado en `CampusTileSourcesConfig.vectorConfig` y renderizado automáticamente en `UsacCampusMap` cuando la capa activa es `CampusMapLayerType.streets` y está permitido por `featureGate(CampusMapFeatures.vectorTiles)`.

### 2.2 Filtro Kalman 2D GPS y Fusión de Brújula
* **Filtro Kalman (`lib/src/core/algorithms/gps_kalman_filter.dart`):** `GpsKalmanFilter` descarta lecturas con `accuracyMeters > maxAccuracyMeters` (35 m por defecto) y aplica predicción + actualización Kalman usando `Position.accuracy` y `Position.timestamp`.
* **Fusión de Rumbo (`lib/src/engine/campus_heading_fusion.dart`):** `CampusHeadingFusion` prioriza el rumbo GPS cuando `speedMps >= 0.8 m/s` y usa el magnetómetro (`FlutterCompass.events`) cuando el usuario está detenido, con suavizado circular sin saltos en 0°/360°.

### 2.3 Cámara Animada y Control de Brújula
* **Archivo:** `lib/src/presentation/widgets/map/campus_map_camera_animator.dart`.
* `CampusMapCameraAnimator` interpola suavemente centro, zoom y rotación (arco angular más corto) con `Curves.easeOutCubic` usando `TickerProviderStateMixin`.
* `CampusMapControls` incorpora el botón interactivo de brújula (`Seguir orientación` / `Reorientar al norte`) y el botón de reporte de alertas.

### 2.4 Turn-by-Turn Inteligente y Rutas Alternativas
* **Archivos:** `lib/src/core/algorithms/a_star.dart`, `lib/src/engine/route_engine.dart`.
* `_generateSteps` fusiona tramos colineales consecutivos (`|diff| <= 30°`) del mismo tipo de superficie, traduce superficies a español natural (`el andador`, `la calle`, `el pasillo techado`, `las gradas`) y añade referencias al edificio cercano dentro de 45 m mediante `_buildingsIndex`.
* `RouteEngine.findAlternativeRoutes` calcula opciones comparables (`pedestrian`, `accessible`, `covered`) y `UsacCampusMap` muestra chips interactivos encima de la tarjeta de ruta activa para alternar entre ellas.

### 2.5 Incidentes en Vivo Tipo Waze
* **Archivos:** `lib/src/models/campus_incident.dart`, `lib/src/engine/campus_incident_repository.dart`, `lib/src/presentation/widgets/map/campus_incident_sheet.dart`.
* `CampusIncidentType` define tipos con radios, expiración y multiplicadores reales en A\* (`closure` bloquea la arista con `double.infinity`, `construction` 3.5x, `gateCongestion` 2.8x, `rainHazard` 2.2x).
* `CampusIncidentRepository` es abstracto (`super.base()`) para conectar backends en tiempo real (Supabase Realtime / WebSockets / REST), con `InMemoryCampusIncidentRepository` limpio por defecto que purga alertas expiradas.
* `UsacCampusMapController.reportIncident(...)` recalcula automáticamente la ruta activa si el incidente afecta el trazado.

### 2.6 Sincronización OTA Real con SHA-256
* **Archivo:** `lib/src/engine/campus_ota_service.dart`.
* `CampusOtaService` descarga un manifiesto JSON versionado (`CampusOtaManifest`), valida los digests **SHA-256** de los 4 archivos (`boundary`, `buildings`, `graph`, `pois`), escribe de forma atómica (`*.tmp` -> `rename`) en `<appSupportDir>/campus_ota_cache/` y recarga `CampusDataRepository`, `RouteEngine` y `SearchEngine` en caliente vía `controller.syncCampusDataOta(...)`.

---

## 3. Checklist de Verificación

- [x] Dependencias open-source MIT / BSD-3-Clause integradas sin conflictos.
- [x] `CampusVectorTileLayer` + estilos claro/oscuro validados con `ThemeReader`.
- [x] `GpsKalmanFilter` + `CampusHeadingFusion` + `CampusMapCameraAnimator` integrados.
- [x] Turn-by-turn agrupado con referencias, rutas alternativas e incidentes penalizando/bloqueando A\*.
- [x] `CampusOtaService` con verificación SHA-256 y recarga en caliente en controlador.
- [x] Suite completa de tests (`flutter test`: 92/92 pruebas exitosas) y `flutter analyze` sin errores ni warnings.
