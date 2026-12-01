# Fase 2: Arquitectura de Librería, Abstracción de Comunidad, Rendimiento y Extensibilidad Comercial

Este documento detalla la implementación de la **Fase 2** sobre `usac_campus_map`, orientada a convertir la librería en un paquete modular, rápido, compatible con backends reales y extensible para monetización comercial.

---

## 1. Modularización de `map_view.dart`

El archivo `lib/src/presentation/widgets/map_view.dart` (que superaba las 2,100 líneas) fue desacoplado en componentes pequeños y enfocados bajo `lib/src/presentation/widgets/map/` (exportados en `lib/usac_campus_map.dart`):

| Archivo | Responsabilidad |
| :--- | :--- |
| `campus_map_features.dart` | Constantes públicas de funcionalidades (`CampusMapFeatures`) para control de acceso / paywall (`offlinePrecache`, `arView`, `vehicleRouting`, `coveredRouting`, `accessibleRouting`). |
| `campus_attribution_chip.dart` | Chip compacto de atribución legal y diálogo informativo con `onAttributionTap`. |
| `campus_search_overlay.dart` | Barra superior flotante de búsqueda expandible y lista desplegable de `SearchResult`. |
| `campus_map_controls.dart` | Botón flotante reutilizable (`CampusFloatingIconButton`), columna derecha de controles (`CampusMapControls`) y selector de modo de ruta (`CampusNavigationModeSelector`). |
| `campus_explore_sheet.dart` | Panel inferior de exploración (`CampusExploreSheet`) con soporte de `placeCardBuilder` y modal `showAllCampusPlacesModal`. |
| `campus_layers_sheet.dart` | Bottom sheet `CampusLayersSheet.show(...)` para cambiar capas, visibilidad de polígonos y caché offline. |
| `campus_map_layer_builder.dart` | Métodos puros (`CampusMapLayerBuilder`) para construir lugares filtrados, polígonos, polilíneas, marcador de usuario y marcadores con clustering por zoom. |

Además, `UsacCampusMap` (`map_view.dart`) incorpora **memoización** sobre:
* `filteredPlaces`: solo se recalcula si cambia la lista de edificios, categoría activa, capa rápida, repositorio comunitario o si el usuario se desplazó >15 metros desde el último cálculo.
* `buildingPolygons`: solo se reconstruye si cambian edificios, edificio seleccionado, capa activa o `UsacMapTheme`.
* `routePolylines`: solo se reconstruye si cambia la instancia de `CampusRoute` o el `UsacMapTheme`.
* `markers` estáticos vs `userLocationMarker`: los pines del campus, clusters por zoom (`mapZoom < 16.8`) e incidentes se memoizan por separado del marcador de ubicación/rumbo del usuario para evitar reconstrucciones en cada tick GPS.

---

## 2. Rendimiento: Índice Espacial y Parseo en Isolate

### 2.1 Índice espacial `SpatialGridIndex<T>`
* **Archivo:** `lib/src/core/algorithms/spatial_grid_index.dart` (exportado en `lib/usac_campus_map.dart`).
* Organiza puntos y bounding boxes de segmentos en una grilla uniforme (`cellSizeDegrees = 0.0005` ≈ 55 m).
* `RouteEngine` (`lib/src/engine/route_engine.dart`) indexa por separado:
  * `_segmentIndex` (3,618 aristas reales del grafo) para acelerar `snapCoordinate`.
  * `_allNodesIndex` (1,470 nodos) y `_roadwayNodesIndex` para acelerar `_findNearestNode`.
* En `findNearest`, si el mejor candidato dentro del radio expandido se ubica en una esquina más allá del radio consultado, ejecuta una consulta de verificación al radio exacto encontrado, garantizando **equivalencia geométrica exacta** respecto al escaneo lineal.

### 2.2 Carga paralela y parseo fuera del hilo UI (`compute`)
* **Archivo:** `lib/src/engine/campus_data_repository.dart`.
* `loadFromAssets(..., {bool useIsolate = true})` descarga en paralelo los 4 activos con `Future.wait` y los decodifica mediante `compute(_parseDatasetStrings, raw)` (de `package:flutter/foundation.dart`, compatible con Mobile, Desktop y Flutter Web sin importar `dart:isolate`).
* También expone `loadFromJsonStringsAsync(...)` para datasets descargados vía OTA/red y conserva `loadFromJson(...)` síncrono.

---

## 3. Abstracción de Comunidad (`CampusCommunityRepository`)

* **Archivo:** `lib/src/engine/campus_community_repository.dart`.
* `CampusCommunityRepository` pasó a ser una clase abstracta (`abstract class`) con constructor generativo `CampusCommunityRepository.base()`, manteniendo los factories `CampusCommunityRepository()`, `.instance` y `.isolated({bool seedMockData = true})` respaldados por `InMemoryCampusCommunityRepository`.
* Agrega métodos asíncronos sobrescribibles para backends remotos (Supabase, Firebase o API REST):
  * `Future<void> refreshTarget(String targetId)`
  * `Future<CampusReview> submitReviewAsync(...)`
  * `Future<void> toggleLikeReviewAsync(String targetId, String reviewId)`
* `CommunityReviewsView` (`lib/src/presentation/widgets/community_reviews_view.dart`) invoca automáticamente `refreshTarget` al inicializarse o cambiar de destino y utiliza `submitReviewAsync` / `toggleLikeReviewAsync`.

---

## 4. Modo Oscuro y Correcciones de Layout Móvil

* **Archivo:** `lib/src/presentation/themes/usac_map_theme.dart`.
* Se incorporó `Brightness brightness` (`isDark`), `const UsacMapTheme.dark(...)`, `UsacMapTheme.fromBrightness(Brightness)` y `UsacMapTheme.fromThemeData(ThemeData)` (usado automáticamente por `UsacCampusMap` cuando `theme` es `null`).
* Se eliminaron colores fijos claros en `FloorSelector`, `PoiDetailSheet`, `CommunityReviewsView`, `RatingClassificationBadge` y los nuevos widgets en `map/`.
* Se corrigieron desbordamientos (`RenderFlex overflow`) en `PoiDetailSheet` y `RatingClassificationBadge` (modo compacto) verificados en pantallas de 360 px de ancho con tipografía ancha.

---

## 5. Extensibilidad para Monetización

`UsacCampusMap` ahora expone sin ensuciar el núcleo de la librería:
* `customMapLayers`: inyectar capas propias de `flutter_map` (pines patrocinados, zonas promocionales, incidentes).
* `placeCardBuilder`: personalizar tarjetas del carrusel inferior.
* `detailSheetFooterBuilder`: inyectar widgets en la parte inferior de `PoiDetailSheet` (cupones, horarios comerciales, botones CTA).
* `featureGate` + `onFeatureGateBlocked`: controlar el acceso a funcionalidades mediante `CampusMapFeatures`.

---

## 6. Nota sobre Versiones de Dependencias

Se mantuvieron estables `flutter_map: ^7.0.2`, `latlong2: ^0.9.1` y `geolocator: ^12.0.0` durante la Fase 2 para garantizar compatibilidad sin cambios mayores rupturistas antes de la selección/integración del motor vectorial en la Fase 3.

---

## 7. Checklist de Verificación

- [x] `SpatialGridIndex` implementado y validado con equivalencia lineal sobre `assets/graph/campus_graph.json`.
- [x] Carga paralela + parseo vía `compute` en `CampusDataRepository`.
- [x] `CampusCommunityRepository` abstraído + `InMemoryCampusCommunityRepository` con `seedMockData` opcional.
- [x] `UsacMapTheme.dark()` y adaptación completa de widgets a tema oscuro.
- [x] `map_view.dart` modularizado bajo `lib/src/presentation/widgets/map/` con memoización y hooks comerciales.
- [x] Documentación actualizada en `docs/`.
- [x] Suite de pruebas completa aprobada (`flutter test`: 68/68 pruebas exitosas) y `flutter analyze` sin errores ni warnings.
