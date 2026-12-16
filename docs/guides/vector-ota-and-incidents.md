# Guía de Mapas Vectoriales (PMTiles), Incidentes en Vivo y OTA

Esta guía muestra cómo habilitar teselas vectoriales/PMTiles, conectar un backend en tiempo real para incidentes tipo Waze y sincronizar mapas vía OTA con verificación SHA-256.

---

## 1. Configurar Teselas Vectoriales con PMTiles (Cloudflare R2 / S3 / Local)

```dart
final tileSources = CampusTileSourcesConfig.developmentDefaults(
  userAgentPackageName: 'com.miempresa.miapp',
  vectorConfig: const CampusVectorTileConfig.pmtiles(
    source: 'https://cdn.midominio.com/usac_campus.pmtiles',
    sourceName: 'protomaps',
    attribution: '© OpenStreetMap contributors',
    attributionUrl: 'https://www.openstreetmap.org/copyright',
  ),
);
```

Al seleccionar la capa **Calles**, `UsacCampusMap` renderizará `CampusVectorTileLayer` adaptándose automáticamente a `UsacMapTheme` claro u oscuro (`theme.isDark`).

---

## 2. Sincronización OTA de Edificios, Grafo y POIs

Formato esperado del archivo `manifest.json` alojado en tu CDN o API:

```json
{
  "version": "2026.12.01",
  "boundary": {
    "url": "https://cdn.midominio.com/ota/usac_boundary.geojson",
    "sha256": "<hex-sha256>"
  },
  "buildings": {
    "url": "https://cdn.midominio.com/ota/usac_buildings.geojson",
    "sha256": "<hex-sha256>"
  },
  "graph": {
    "url": "https://cdn.midominio.com/ota/campus_graph.json",
    "sha256": "<hex-sha256>"
  },
  "pois": {
    "url": "https://cdn.midominio.com/ota/usac_pois_and_indoors.json",
    "sha256": "<hex-sha256>"
  }
}
```

Uso en la app cliente:

```dart
final otaService = CampusOtaService();

// 1. Al iniciar: carga desde caché OTA si ya existe, o assets empaquetados si no
await _controller.loadData(otaService: otaService);

// 2. En segundo plano: verifica si hay nueva versión y recarga en caliente
final result = await _controller.syncCampusDataOta(
  manifestUri: Uri.parse('https://cdn.midominio.com/ota/manifest.json'),
  otaService: otaService,
);
if (result.updated) {
  debugPrint('Mapa actualizado a versión ${result.toVersion}');
}
```

---

## 3. Incidentes Tipo Waze (`CampusIncidentRepository`)

Por defecto el controlador usa `InMemoryCampusIncidentRepository`. Para sincronizar alertas entre usuarios reales, extiende `CampusIncidentRepository` con `super.base()`:

```dart
class MiIncidentRepository extends CampusIncidentRepository {
  MiIncidentRepository() : super.base();
  // Sobrescribe getActiveIncidents, refreshIncidents, reportIncidentAsync y confirmIncidentAsync
}

final controller = UsacCampusMapController(
  incidentRepository: MiIncidentRepository(),
);
```

Los reportes de `CampusIncidentType.closure` bloquean automáticamente las aristas afectadas en A\* y recalculan la ruta activa del usuario.
