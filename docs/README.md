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
| **Hoja de Ruta** | [`roadmap/master-plan.md`](roadmap/master-plan.md) | Plan maestro por fases (Fase 1 completada; Fases 2 y 3 planificadas) para llevar la librería a nivel Waze / Google Maps en una aplicación comercial. |
| **Hoja de Ruta** | [`roadmap/phase-1-hardening.md`](roadmap/phase-1-hardening.md) | Registro técnico detallado de la Fase 1: blindaje legal de teselas, correcciones de bugs críticos, soporte Web, cambios de API y verificación. |
| **Guías Prácticas** | [`guides/tile-providers-setup.md`](guides/tile-providers-setup.md) | Ejemplos listos para producción con MapTiler, Mapbox, Stadia Maps, servidor propio / Cloudflare R2, modo 100% offline y manejo de atribución. |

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
