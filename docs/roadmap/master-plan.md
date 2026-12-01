# Plan Maestro de Evolución por Fases (`usac_campus_map`)

**Objetivo estratégico:** Convertir `usac_campus_map` en una librería de mapas y navegación de nivel **Waze / Google Maps** para el Campus Central de la USAC (y extensible a otros entornos), preparada técnica y legalmente para su uso dentro de una **aplicación comercial monetizable**.

---

## Resumen de Fases

```mermaid
flowchart LR
    F1["Fase 1: Blindaje Legal y Bugs Críticos"] --> F2["Fase 2: Arquitectura de Librería y Rendimiento"]
    F2 --> F3["Fase 3: Experiencia Waze / Google Maps y Datos Dinámicos"]
```

| Fase | Enfoque principal | Estado | Documento detallado |
| :---: | :--- | :---: | :--- |
| **Fase 1** | Eliminación de tiles ilegales, política de precacheo, atribución obligatoria y corrección de bugs críticos | **Completada** | [`phase-1-hardening.md`](phase-1-hardening.md) |
| **Fase 2** | Modularización de UI, abstracción de backend de comunidad, rendimiento (`compute`, memoización, `SpatialGridIndex`), modo oscuro y extensibilidad comercial | **Completada** | [`phase-2-architecture.md`](phase-2-architecture.md) |
| **Fase 3** | Mapas vectoriales (PMTiles / rotación legible), cámara fluida + brújula, filtro Kalman GPS, instrucciones turn-by-turn inteligentes, OTA SHA-256 y alertas en vivo | **Completada** | [`phase-3-waze-experience.md`](phase-3-waze-experience.md) |

---

## Detalle del Alcance por Fase

### Fase 1: Blindaje Legal + Estabilización Crítica
* Sustituir endpoints privados de Google Maps por un sistema configurable (`CampusTileSourcesConfig`) con presets comerciales (`mapTiler`, `mapbox`, `stadiaMaps`, `selfHosted`) y defaults seguros de desarrollo.
* Bloquear precacheo masivo cuando la fuente configurada no lo autoriza (`allowBulkPrecache == false`, `TilePrecachePolicyException`).
* Mostrar atribución legal obligatoria siempre visible sobre el mapa con callback `onAttributionTap`.
* Eliminar excepciones silenciosas o spam en modo offline (`CampusOfflineTileProvider`) y errores de plataforma en `geolocator` (ej. Linux desktop).
* Corregir llamadas a `search()` dentro de `build()`, cálculo de ETA según modo de transporte y velocidad real, cooldown de recálculo de ruta, toggle real de likes y exposición de `hasCoveredPaths`.

### Fase 2: Arquitectura Limpia de Librería y Optimización
1. **Refactor modular de `map_view.dart`:**
   * Dividir `UsacCampusMap` en widgets enfocados (`CampusSearchOverlay`, `CampusExploreSheet`, `CampusMapControls`, `CampusLayersSheet`, `CampusMapLayersBuilder`).
2. **Desacoplamiento de backend (Inversión de Dependencias):**
   * Definir interfaz abstracta `CampusCommunityDataSource` / `CampusCommunityRepository` para permitir conectar Supabase, Firebase o API REST propia con reseñas reales, moderación y likes persistentes (manteniendo una implementación `InMemoryCampusCommunityRepository` para demos/tests).
3. **Rendimiento y Fluidez:**
   * Mover el parseo inicial de GeoJSON/grafo a `Isolate.run()` en `CampusDataRepository`.
   * Memoizar listas de polígonos y marcadores en lugar de reconstruirlos en cada evento GPS.
   * Indexar espacialmente nodos y segmentos (grid espacial) en `RouteEngine` y `SnapToPath` para búsquedas $O(1)$ aproximadas en lugar de escaneo lineal.
   * Clustering o nivel de detalle por zoom (LOD) para evitar saturación visual cuando haya cientos de pines.
4. **Extensibilidad para Monetización y Branding:**
   * Exponer builders/slots limpios en `UsacCampusMap`: `customMapLayers`, `placeCardBuilder`, `detailSheetFooterBuilder`, `onFeatureGate`.
   * Soporte completo de **modo oscuro** (`UsacMapTheme.dark()` y adaptación automática al `ThemeData` de la app anfitriona).
   * Actualización controlada de dependencias (`flutter_map`, `geolocator`, `flutter_lints`) verificando compatibilidad.

### Fase 3: Experiencia Nivel Waze / Google Maps
1. **Motor de Teselas Vectoriales + Estilo Propio:**
   * Soportar vector tiles (PMTiles / Protomaps con `vector_map_tiles` o puente MapLibre) para que al rotar el mapa los nombres permanezcan horizontales, el zoom sea nítido en cualquier densidad de pantalla y el campus completo quepa offline en pocos megabytes.
2. **Cámara y Sensores de Nivel Navegación:**
   * Transiciones animadas de cámara (`AnimationController` sobre centro, zoom y rotación).
   * Fusión de rumbo GPS + magnetómetro/brújula cuando el usuario camina lento o está detenido, con botón de reorientar al norte visible en pantalla.
3. **Motor Turn-by-Turn Inteligente y Filtro GPS:**
   * Suavizado de coordenadas GPS (filtro por `accuracy` + Kalman/EMA) para evitar saltos entre edificios.
   * Agrupación de aristas colineales en pasos limpios y referencias a hitos reales (*"Gire a la derecha después de Edificio T-3"*).
   * Comparación visual de rutas alternativas antes de iniciar (Más rápida / Accesible / Techada).
4. **Datos Vivos (OTA) y Capa Social Tipo Waze:**
   * Sincronización OTA versionada de `buildings`, `graph` (incluyendo levantamiento real de aristas `covered`) y `pois` con caché local.
   * Capa de reportes e incidentes en tiempo real (paso cerrado, parqueo lleno, fila en garita, zona resbalosa) con expiración temporal y contribución al cálculo de ruta.
