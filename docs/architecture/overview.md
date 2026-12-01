# Arquitectura Actual de `usac_campus_map`

Este documento describe la estructura interna de la librería `usac_campus_map` (`pubspec.yaml` versión `0.5.1`), sus módulos, contratos de datos, inventario cartográfico y limitaciones técnicas conocidas que guían las Fases 2 y 3.

---

## 1. Visión General por Capas

```mermaid
flowchart TD
    subgraph Presentation["Capa de Presentación (lib/src/presentation)"]
        MapView["UsacCampusMap (map_view.dart)"]
        MapModules["Submódulos (widgets/map/*): SearchOverlay · MapControls · ExploreSheet · LayersSheet · AttributionChip · LayerBuilder"]
        Theme["UsacMapTheme (Light & Dark)"]
        Widgets["TurnByTurnBanner · ActiveRouteSummaryCard · PoiDetailSheet · FloorSelector · CampusCategoryBar · CampusPlaceCard · CommunityReviewsView"]
        TileProviders["CampusDiskTileProvider · CampusOfflineTileProvider"]
    end

    subgraph Controllers["Capa de Control (lib/src/controllers)"]
        Controller["UsacCampusMapController (ChangeNotifier)"]
    end

    subgraph Engine["Motores de Negocio (lib/src/engine)"]
        DataRepo["CampusDataRepository (compute Isolate)"]
        RouteEng["RouteEngine (A* + SpatialGridIndex)"]
        SearchEng["SearchEngine (Búsqueda Difusa con Alias)"]
        NavEng["RealtimeNavigationEngine"]
        Voice["NavigationVoiceNotifier"]
        Community["CampusCommunityRepository (Abstract) + InMemoryCampusCommunityRepository"]
    end

    subgraph Core["Núcleo Algorítmico y Offline (lib/src/core)"]
        AStar["AStar + PriorityQueue"]
        Snap["SnapToPath"]
        Spatial["SpatialGridIndex"]
        Dist["DistanceCalculator"]
        OfflineMeta["OfflineTilePackage · TileIndex"]
    end

    subgraph Models["Modelos de Dominio (lib/src/models)"]
        Domain["CampusBuilding · CampusNode · CampusEdge · CampusPoi · IndoorFloor · CampusRoute · NavigationMode · NavigationTrackingState · CampusReview · RatingClassificationConfig · CampusTileSourcesConfig"]
    end

    Presentation --> Controllers
    MapView --> MapModules
    MapView --> TileProviders
    MapView --> Theme
    MapView --> Widgets
    Controllers --> Engine
    RouteEng --> AStar
    RouteEng --> Snap
    RouteEng --> Spatial
    RouteEng --> Dist
    NavEng --> Snap
    NavEng --> Dist
    NavEng --> Voice
    TileProviders --> OfflineMeta
    Engine --> Models
    Presentation --> Models
```

---

## 2. Responsabilidad de Cada Módulo

### 2.1 `lib/usac_campus_map.dart` (Barrel File Público)
Exporta toda la API pública del paquete: controlador, algoritmos, utilidades offline, motores, modelos, tema y widgets de presentación.

### 2.2 `lib/src/models/`
* **`campus_building.dart`**: `CampusBuilding` y `BuildingEntrance`. Parsea GeoJSON de edificios (polígonos, centroide, pisos, entradas peatonales con `nearestNodeId`).
* **`campus_node.dart` / `campus_edge.dart`**: Nodos y aristas ponderadas del grafo topológico (`type`: `roadway`, `walkway`, `stairs`, `covered`).
* **`campus_poi.dart` / `indoor_floor.dart`**: Puntos de interés interiores y pisos por edificio.
* **`campus_route.dart` / `navigation_mode.dart` / `navigation_tracking_state.dart`**: Representación de rutas (`points`, `nodes`, `edges`, `steps`), modos (`pedestrian`, `accessible`, `covered`, `vehicle`) y estado en tiempo real (`snappedPosition`, `distanceToNextStep`, `remainingDistance`, `remainingDurationSeconds`, `isOffRoute`, `hasArrived`).
* **`campus_review.dart` / `rating_classification.dart`**: Reseñas con pseudónimo, agregados y clasificación configurable por categoría (`sanitarios`, `general` o personalizada).
* **`campus_tile_config.dart`** *(introducido en Fase 1)*: `CampusTileLayerConfig`, `CampusTileSourcesConfig` y `TilePrecachePolicyException` para configurar proveedores legales de teselas y controlar políticas de caché/precacheo.

### 2.3 `lib/src/core/`
* **`algorithms/a_star.dart` y `priority_queue.dart`**: Implementación de búsqueda A\* sobre `adjacencyList` con pesos diferenciados por `NavigationMode` y generación de pasos `RouteStep`.
* **`algorithms/snap_to_path.dart`**: Proyección ortogonal en plano local aproximado (lat/lng a metros) para ajustar coordenadas GPS sobre segmentos de ruta o red peatonal.
* **`algorithms/spatial_grid_index.dart`** *(introducido en Fase 2)*: Índice espacial de grilla uniforme para consultas por radio y vecino más cercano en $O(1)$ amortizado.
* **`utils/distance_calculator.dart`**: Distancia Haversine, rumbo inicial (`calculateBearing`) y prueba punto-en-polígono (`isPointInPolygon`).
* **`offline/tile_coordinates.dart` y `offline_tile_package.dart`**: Conversión Slippy Map (`TileIndex`) y descriptor de límites/zoom (`OfflineTilePackage.usacCampusDefault()`).

### 2.4 `lib/src/engine/`
* **`campus_data_repository.dart`**: Carga paralela y decodificación en background (`compute` Isolate en `loadFromAssets` / `loadFromJsonStringsAsync`, manteniendo `loadFromJson` síncrono). Expone `hasCoveredPaths`.
* **`route_engine.dart`**: Resuelve origen (con `snapCoordinate` acelerado por `SpatialGridIndex`), busca entradas óptimas del edificio o POI destino y ejecuta `AStar`.
* **`search_engine.dart`**: Búsqueda difusa con normalización de tildes/ñ, distancia de Levenshtein, aliases populares sancarlistas (`_sancarlistaAliases`, ej. `"el iglu"`, `"fiusac"`, `"5b"`) y filtrado por categoría.
* **`realtime_navigation_engine.dart` y `navigation_voice_notifier.dart`**: Seguimiento continuo por GPS, cálculo de ETA por modo/velocidad, detección de llegada, detección de desvío fuera de ruta con cooldown configurable, recálculo y emisión de avisos de voz.
* **`campus_community_repository.dart`**: Contrato abstracto `CampusCommunityRepository` con métodos síncronos/asíncronos y su implementación local `InMemoryCampusCommunityRepository` (con `seedMockData` opcional).

### 2.5 `lib/src/controllers/`
* **`usac_campus_map_controller.dart`**: `ChangeNotifier` central que coordina `CampusDataRepository`, `RouteEngine`, `SearchEngine`, `RealtimeNavigationEngine`, `MapController` (`flutter_map`), capas activas (`CampusMapLayerType`), fuentes de teselas (`CampusTileSourcesConfig`) y caché en disco.

### 2.6 `lib/src/presentation/`
* **`widgets/map_view.dart`**: Orquestador principal `UsacCampusMap` (`MapView`) con memoización de capas/lugares y hooks de extensibilidad comercial (`customMapLayers`, `placeCardBuilder`, `detailSheetFooterBuilder`, `featureGate`).
* **`widgets/map/`** *(introducido en Fase 2)*: Submódulos desacoplados (`CampusSearchOverlay`, `CampusMapControls`, `CampusNavigationModeSelector`, `CampusExploreSheet`, `CampusLayersSheet`, `CampusAttributionChip`, `CampusMapLayerBuilder`, `CampusMapFeatures`).
* **`offline/campus_disk_tile_provider.dart`**: `TileProvider` cache-first en disco (`<appSupportDir>/map_tiles_cache/<namespace>/<z>/<x>/<y>.tile`) respetando `allowDiskCache` y `allowBulkPrecache`.
* **`offline/campus_offline_tile_provider.dart`**: `TileProvider` para assets locales empaquetados con fallback silencioso a tesela transparente.
* **`themes/usac_map_theme.dart`**: Tema visual configurable (`UsacMapTheme` y `UsacMapTheme.dark()` / `fromBrightness`) e inyección de `tileSources` y `tileProvider`.

---

## 3. Inventario del Dataset Empaquetado (`assets/`)

Datos verificados directamente sobre los archivos incluidos en el paquete:

| Archivo | Tamaño aproximado | Contenido real |
| :--- | :---: | :--- |
| `assets/geojson/usac_boundary.geojson` | ~364 KB (junto a `buildings`) | Polígono del perímetro del Campus Central USAC |
| `assets/geojson/usac_buildings.geojson` | ~364 KB (total `assets/geojson`) | **248** features de edificios, plazas, parqueos, garitas y áreas verdes |
| `assets/graph/campus_graph.json` | ~656 KB | **1,470** nodos y **3,618** aristas (`roadway`: 1,976; `walkway`: 1,590; `stairs`: 52; `covered`: 0) |
| `assets/pois/usac_pois_and_indoors.json` | ~16 KB | **8** edificios con información interior y **41** POIs |

> [!NOTE]
> El grafo actual contiene **0 aristas con `type == 'covered'`**. Por ello, aunque `NavigationMode.covered` existe en el motor de ruteo, actualmente no hay pasillos techados etiquetados en `campus_graph.json` y los controladores exponen `hasCoveredPaths` para informarlo a la interfaz.

---

## 4. Flujo de Datos Principal

1. La app cliente instancia `UsacCampusMapController` y llama `await controller.loadData()`.
2. `CampusDataRepository` decodifica los GeoJSON/JSON y construye índices (`buildingsById`, `nodesById`, `adjacencyList`, `poisById`).
3. `UsacCampusMap` escucha al controlador (`addListener`) y renderiza capas en `FlutterMap`.
4. Cuando `geolocator` reporta una posición, `UsacCampusMap` llama a `controller.updateRealtimeUserPosition(...)` con lat/lng, rumbo (`heading`) y velocidad (`speed`).
5. Si hay navegación activa, `RealtimeNavigationEngine` proyecta la posición sobre la ruta, actualiza métricas de progreso/ETA y dispara `onDeviationDetected` si se supera el umbral y el cooldown.

---

## 5. Estado de Evolución

Las tres fases del plan maestro quedaron completadas:
* **Fase 1:** Blindaje legal de teselas, atribución y correcciones críticas ([`phase-1-hardening.md`](../roadmap/phase-1-hardening.md)).
* **Fase 2:** Modularización de `map_view.dart`, `SpatialGridIndex`, parseo en `compute`, abstracción de `CampusCommunityRepository`, modo oscuro y hooks comerciales ([`phase-2-architecture.md`](../roadmap/phase-2-architecture.md)).
* **Fase 3:** Teselas vectoriales/PMTiles, `GpsKalmanFilter`, `CampusHeadingFusion` + `CampusMapCameraAnimator`, turn-by-turn agrupado con referencias y alternativas, `CampusIncidentRepository` y `CampusOtaService` con SHA-256 ([`phase-3-waze-experience.md`](../roadmap/phase-3-waze-experience.md)).

> **Nota sobre datos de campo:** El archivo empaquetado `assets/graph/campus_graph.json` conserva 0 aristas `covered` hasta realizar el levantamiento físico de pasillos techados, los cuales pueden desplegarse sin actualizar la app mediante `CampusOtaService`.
