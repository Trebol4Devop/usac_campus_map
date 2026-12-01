# Documentación Técnica de `usac_campus_map`

Bienvenido a la documentación técnica y de arquitectura de **`usac_campus_map`**, la librería Flutter de mapas, ruteo multimodal y navegación en tiempo real para el Campus Central de la Universidad de San Carlos de Guatemala (USAC).

Esta carpeta está estructurada por dominio técnico para que cualquier desarrollador que se integre al proyecto entienda:
1. Cómo funciona internamente la librería.
2. Qué restricciones legales y comerciales aplican al monetizar una app basada en ella.
3. En qué fase de evolución se encuentra el proyecto y qué sigue.
4. Cómo configurar proveedores de mapas legales y seguros en producción.

---

## Índice de Documentos

| Categoría | Documento | Propósito |
| :--- | :--- | :--- |
| **Arquitectura** | [`architecture/overview.md`](architecture/overview.md) | Capas internas (`models`, `core`, `engine`, `controllers`, `presentation`), flujo de estado, inventario del dataset empaquetado y limitaciones conocidas. |
| **Legal y Comercial** | [`legal/tiles-and-licensing.md`](legal/tiles-and-licensing.md) | Restricciones de Google Maps / OSM / Esri, reglas de precacheo masivo (`allowBulkPrecache`), atribución obligatoria y opciones comerciales recomendadas. |
| **Hoja de Ruta** | [`roadmap/master-plan.md`](roadmap/master-plan.md) | Plan maestro por fases (Fase 1, Fase 2 y Fase 3) para llevar la librería a nivel Waze / Google Maps en una aplicación comercial. |
| **Hoja de Ruta** | [`roadmap/phase-1-hardening.md`](roadmap/phase-1-hardening.md) | Registro técnico detallado de la Fase 1: blindaje legal de teselas, correcciones de bugs críticos, cambios de API y verificación. |
| **Hoja de Ruta** | [`roadmap/phase-2-architecture.md`](roadmap/phase-2-architecture.md) | Registro técnico de la Fase 2: modularización UI, `SpatialGridIndex`, parseo en `compute`, abstracción de comunidad, modo oscuro y hooks comerciales. |
| **Hoja de Ruta** | [`roadmap/phase-3-waze-experience.md`](roadmap/phase-3-waze-experience.md) | Registro técnico de la Fase 3: vector tiles/PMTiles, filtro Kalman GPS, cámara animada + brújula, turn-by-turn inteligente, incidentes y OTA SHA-256. |
| **Guías Prácticas** | [`guides/tile-providers-setup.md`](guides/tile-providers-setup.md) | Ejemplos listos para producción con MapTiler, Mapbox, Stadia Maps, servidor propio / Cloudflare R2 (PMTiles/XYZ), modo 100% offline y manejo de atribución. |
| **Guías Prácticas** | [`guides/commercial-extensibility.md`](guides/commercial-extensibility.md) | Integración de backend remoto de reseñas, modo oscuro, capas patrocinadas (`customMapLayers`), `detailSheetFooterBuilder` y `featureGate`. |
| **Guías Prácticas** | [`guides/vector-ota-and-incidents.md`](guides/vector-ota-and-incidents.md) | Configuración de teselas vectoriales PMTiles, manifiesto OTA con SHA-256 y repositorio de alertas en vivo tipo Waze. |

---

## Documentación Histórica Complementaria

* [`../doc/guia_implementacion_cliente.md`](../doc/guia_implementacion_cliente.md): Guía original de integración rápida en apps cliente (configuración inicial de `pubspec.yaml`, esquemas de reseñas y ejemplos básicos de uso).

---

## Convenciones para Futuras Fases

Al implementar nuevos hitos o fases representativas:

1. **Arquitectura:** Actualizar [`architecture/overview.md`](architecture/overview.md) si cambian los módulos principales, flujos de datos o contratos públicos.
2. **Hoja de Ruta:** Crear un documento dedicado por fase dentro de `docs/roadmap/` (por ejemplo `phase-2-architecture.md`, `phase-3-waze-experience.md`) y actualizar el estado en [`roadmap/master-plan.md`](roadmap/master-plan.md).
3. **Guías:** Agregar nuevas guías en `docs/guides/` para cada capacidad configurable por la app consumidora (por ejemplo, repositorio remoto de reseñas, capas patrocinadas o actualizaciones OTA).
4. **Regla de verificación:** Toda afirmación sobre métricas de datasets, comportamiento de motores o pruebas aprobadas debe respaldarse con código y resultados reales de `flutter test` y `flutter analyze`.
