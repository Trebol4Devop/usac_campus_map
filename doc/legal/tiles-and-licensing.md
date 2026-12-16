# Marco Legal de Teselas, Caché Offline y Licenciamiento Comercial

Este documento define las reglas legales y de cumplimiento necesarias para usar `usac_campus_map` en una **aplicación comercial o monetizada** (por ejemplo, con suscripciones, publicidad o servicios pagos en Google Play / App Store).

---

## 1. Riesgos Detectados y Eliminados en Fase 1

En la versión inicial del paquete existían dos riesgos críticos incompatibles con una app comercial:

1. **Endpoints no autorizados de Google Maps (`mt{s}.google.com/vt/lyrs=...`)**:
   * **Problema:** Esas URLs pertenecen a la infraestructura privada de Google Maps y **no forman parte de una API pública autorizada** para consumo directo mediante `TileLayer`. Además, el módulo de caché offline ejecutaba descargas masivas en lote (`precacheArea`) guardando las teselas en disco.
   * **Consecuencia en producción:** Violación directa de los Términos de Servicio de Google Maps Platform, bloqueo por cuota/IP (HTTP 403/429), riesgo de rechazo o suspensión de la app en Google Play / App Store y exposición legal al monetizar.
   * **Estado:** **Eliminado por completo en Fase 1.** Ningún archivo del paquete contiene referencias a `google.com`.

2. **Uso comercial o descarga masiva sobre `tile.openstreetmap.org` y endpoints públicos sin licencia**:
   * **Problema:** Los servidores de teselas estándar de OpenStreetMap (`tile.openstreetmap.org`) son donados para visualización ligera; su [Tile Usage Policy](https://operations.osmfoundation.org/policies/tiles/) **prohíbe estrictamente el precacheo masivo** y exige no sobrecargarlos desde apps comerciales de alto tráfico. De igual forma, el servicio público de Esri ArcGIS requiere aceptar sus términos y prohíbe descarga masiva offline sin licenciamiento comercial.
   * **Solución en Fase 1:** Los defaults de desarrollo mantienen `allowBulkPrecache: false`, impidiendo cualquier descarga masiva accidental mediante `TilePrecachePolicyException` hasta que el cliente configure una fuente comercial o auto-alojada autorizada.

---

## 2. Política de Caché y Precacheo de la Librería

`CampusTileLayerConfig` separa explícitamente dos capacidades independientes:

| Bandera | Significado | Uso típico |
| :--- | :--- | :--- |
| `allowDiskCache` | Caché oportunista en disco de teselas que el usuario ya visualizó durante la navegación normal. | `true` en la mayoría de proveedores que respetan cabeceras estándar; puede ponerse `false` si un contrato de proveedor prohíbe persistencia local. |
| `allowBulkPrecache` | Descarga anticipada por área (`precacheUsacCampusLayer` / `precacheArea`) de cientos o miles de teselas. | **`false` por defecto.** Solo debe activarse (`true`) en servidores propios (ej. Cloudflare R2 / S3 / TileServer GL / Protomaps) o planes comerciales que incluyan explícitamente uso offline (ej. ciertos planes de Mapbox o contratos enterprise). |

> [!WARNING]
> Activar `allowBulkPrecache: true` sobre un proveedor de terceros cuyo plan no autoriza descarga offline es responsabilidad exclusiva del integrador y puede violar los términos del proveedor contratado.

---

## 3. Atribución Legal Obligatoria

Prácticamente todos los proveedores cartográficos —incluida la licencia **ODbL** de los datos de OpenStreetMap y las licencias comerciales de MapTiler, Mapbox, Stadia Maps y Esri— exigen mostrar **atribución visible** mientras el mapa esté en pantalla.

En `usac_campus_map`:
* Cada `CampusTileLayerConfig` declara `attribution` y `attributionUrl`.
* `CampusTileSourcesConfig` también define `offlineAttribution` y `offlineAttributionUrl` para el modo sin conexión (`Cartografía Campus USAC © OpenStreetMap contributors`).
* `UsacCampusMap` renderiza permanentemente la etiqueta compacta de atribución sobre el mapa y permite tocarla para ver el texto completo y abrir el enlace legal mediante `onAttributionTap`.

---

## 4. Opciones Recomendadas para Producción Comercial

Tabla comparativa orientada a una app comercial enfocada en Guatemala / Campus Central USAC:

| Opción | Modelo de costos aprox. | ¿Permite app monetizada? | ¿Permite precacheo offline? | Recomendación |
| :--- | :--- | :---: | :---: | :--- |
| **Protomaps / PMTiles en Cloudflare R2 o S3** *(generado desde OSM)* | Muy bajo (almacenamiento + egress casi nulo en R2; frecuentemente < $5/mes) | Sí (cumpliendo atribución ODbL `© OpenStreetMap contributors`) | **Sí** (tú controlas el servidor/archivo) | **Mejor opción costo/beneficio** para escalar y tener mapas offline propios (objetivo Fase 3). |
| **Servidor propio con TileServer GL / OpenMapTiles** | Costo de VPS / CDN propio | Sí (con atribución OSM) | **Sí** | Excelente si deseas servir raster o vector tiles personalizados sin depender de terceros por petición. |
| **MapTiler Cloud** | Tier gratuito limitado (no comercial o con tope) + planes pagos accesibles | Sí (en plan comercial) | No en planes estándar (revisar plan offline/data) | Muy buena opción rápida para lanzar calles e híbrido/satélite con `CampusTileSourcesConfig.mapTiler(...)`. |
| **Mapbox** | Pago por uso (generoso free tier en cargas móviles) | Sí | Limitado según SDK/términos del plan | Buena calidad satelital y SDK sólido; revisar límites de caché raster fuera de su SDK nativo. |
| **Stadia Maps** | Planes pagos según peticiones mensuales | Sí (en plan comercial) | No en planes estándar | Alternativa limpia para mapas de calles basados en OSM. |
| **Defaults de desarrollo (`developmentDefaults`)** | $0 (OSM + Esri público) | **No recomendado en producción monetizada** | **Bloqueado (`false`)** | Solo para pruebas locales y desarrollo inicial. |

---

## 5. Licencia del Código de la Librería

El archivo [`LICENSE`](../../LICENSE) en la raíz del repositorio declara una **licencia propietaria y confidencial** a favor de **Trebol4Devop**:
* El código fuente, documentación y activos propios (`assets/`) no son de dominio público ni Open Source.
* Para usarla en una app comercial propia o de clientes autorizados, debe distribuirse como **dependencia privada** (repositorio Git privado o ruta local en monorepo) y no publicarse abiertamente en `pub.dev` sin cambiar intencionalmente su modelo de licenciamiento.
* Los datos derivados de OpenStreetMap incluidos en el mapa base o atribuidos como `© OpenStreetMap contributors` requieren mantener visible la atribución correspondiente bajo ODbL.
