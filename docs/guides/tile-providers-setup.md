# Guía de Configuración de Proveedores de Teselas Legales

Esta guía muestra cómo configurar las fuentes de mapas en `usac_campus_map` según tu entorno (desarrollo, producción comercial con proveedores de nube o infraestructura propia offline).

---

## 1. Modo Desarrollo (`developmentDefaults`)

Ideal para pruebas locales sin API keys. Utiliza OpenStreetMap para calles y Esri World Imagery para satélite/híbrido, con descarga masiva offline **deshabilitada por política** (`allowBulkPrecache: false`).

```dart
final controller = UsacCampusMapController(
  tileSources: CampusTileSourcesConfig.developmentDefaults(
    userAgentPackageName: 'com.miempresa.miapp',
  ),
);
```

> [!IMPORTANT]
> No publiques una aplicación comercial de alto tráfico usando `developmentDefaults()`. Para producción, configura uno de los proveedores siguientes.

---

## 2. Producción Comercial con Proveedor Gestionado

Puedes inyectar la configuración directamente en `UsacMapTheme` o en `UsacCampusMapController`.

### Opción A: MapTiler
```dart
const tileSources = CampusTileSourcesConfig.mapTiler(
  apiKey: String.fromEnvironment('MAPTILER_API_KEY'),
  userAgentPackageName: 'com.miempresa.miapp',
);
```

### Opción B: Mapbox
```dart
const tileSources = CampusTileSourcesConfig.mapbox(
  accessToken: String.fromEnvironment('MAPBOX_ACCESS_TOKEN'),
  userAgentPackageName: 'com.miempresa.miapp',
);
```

### Opción C: Stadia Maps (solo calles / híbrido configurable)
```dart
const tileSources = CampusTileSourcesConfig.stadiaMaps(
  apiKey: String.fromEnvironment('STADIA_API_KEY'),
  userAgentPackageName: 'com.miempresa.miapp',
);
```

> [!TIP]
> Nunca dejes tus API keys en texto plano dentro del repositorio si distribuyes código; inyéctalas mediante `--dart-define` o configuración segura de entorno y restringe la clave por Package Name / Bundle ID en el panel del proveedor.

---

## 3. Infraestructura Propia (Cloudflare R2, S3 o TileServer GL) con Modo Offline Autorizado

Si alojas tus propios tiles generados a partir de OpenStreetMap (por ejemplo, sirviendo archivos XYZ desde un bucket o proxy propio de Cloudflare R2 / TileServer GL), puedes habilitar el botón **"Guardar campus en caché"** (`allowBulkPrecache: true`):

```dart
final tileSources = CampusTileSourcesConfig.selfHosted(
  streetsUrlTemplate: 'https://tiles.midominio.com/streets/{z}/{x}/{y}.png',
  satelliteUrlTemplate: 'https://tiles.midominio.com/satellite/{z}/{x}/{y}.jpg',
  hybridUrlTemplate: 'https://tiles.midominio.com/hybrid/{z}/{x}/{y}.jpg',
  attribution: '© OpenStreetMap contributors · Tiles MiEmpresa',
  attributionUrl: 'https://www.openstreetmap.org/copyright',
  userAgentPackageName: 'com.miempresa.miapp',
  allowDiskCache: true,
  allowBulkPrecache: true,
);
```

---

## 4. Manejo del Tap en la Atribución Legal

`UsacCampusMap` renderiza automáticamente la atribución visible de la capa activa. Para abrir el enlace de licencia o términos cuando el usuario toque el aviso legal, conecta `onAttributionTap` (por ejemplo con `url_launcher` en tu app):

```dart
UsacCampusMap(
  controller: _controller,
  theme: UsacMapTheme(
    primaryColor: const Color(0xFF002B49),
    accentColor: const Color(0xFFD4AF37),
    tileSources: tileSources,
  ),
  onAttributionTap: (url) {
    // Ejemplo en tu app cliente usando url_launcher:
    // launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    debugPrint('Abrir atribución legal: $url');
  },
)
```

---

## 5. Modo 100% Offline sin Servidor Externo

Si tu aplicación incluye teselas propias en sus assets (`assets/tiles/{z}/{x}/{y}.png`) o desea mostrar únicamente los polígonos vectoriales del campus sin descargar nada de internet:

```dart
const theme = UsacMapTheme(
  offlineOnly: true,
);
```

Si falta alguna tesela en `assets/tiles/`, `CampusOfflineTileProvider` responderá de forma silenciosa con una imagen transparente sin generar errores en consola.
