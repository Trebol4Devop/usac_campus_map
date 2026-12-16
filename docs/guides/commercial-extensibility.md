# Guía de Extensibilidad Comercial y Backend Real

Esta guía muestra cómo conectar un backend real de reseñas, activar modo oscuro, insertar pines o tarjetas patrocinadas y controlar funciones PRO en una aplicación monetizada basada en `usac_campus_map`.

---

## 1. Conectar un Backend Real de Reseñas (Supabase / Firebase / API REST)

Extiende `CampusCommunityRepository` llamando a `super.base()` y sobrescribe los métodos de consulta y persistencia:

```dart
import 'package:usac_campus_map/usac_campus_map.dart';

class MiBackendCommunityRepository extends CampusCommunityRepository {
  final InMemoryCampusCommunityRepository _cache =
      InMemoryCampusCommunityRepository.isolated(seedMockData: false);

  MiBackendCommunityRepository() : super.base();

  @override
  Future<void> refreshTarget(String targetId) async {
    // 1. Consulta tu API / Supabase aquí
    // 2. Actualiza la caché local con los datos recibidos
  }

  @override
  Future<CampusReview> submitReviewAsync({
    required String targetId,
    required String targetType,
    required String targetCategory,
    required int rating,
    String? comment,
    Map<String, bool>? tags,
    String authorAlias = 'Estudiante Sancarlista',
    String? authorCarrera,
    bool authorIsVerified = true,
  }) async {
    // 1. Envía el POST/upsert a tu backend
    // 2. Actualiza la caché local para reflejarlo de inmediato en UI
    return _cache.submitReview(
      targetId: targetId,
      targetType: targetType,
      targetCategory: targetCategory,
      rating: rating,
      comment: comment,
      tags: tags,
      authorAlias: authorAlias,
      authorCarrera: authorCarrera,
      authorIsVerified: authorIsVerified,
    );
  }

  @override
  Future<void> toggleLikeReviewAsync(String targetId, String reviewId) async {
    // Envía toggle al backend y refleja en caché local
    _cache.toggleLikeReview(targetId, reviewId);
  }

  @override
  CampusRatingAggregate getAggregate(String targetId, {String? category}) =>
      _cache.getAggregate(targetId, category: category);

  @override
  RatingClassificationConfig getClassification(String category) =>
      _cache.getClassification(category);

  @override
  List<CampusReview> getReviews(String targetId) => _cache.getReviews(targetId);

  @override
  bool isReviewLiked(String reviewId) => _cache.isReviewLiked(reviewId);

  @override
  void registerClassification(RatingClassificationConfig config) =>
      _cache.registerClassification(config);

  @override
  CampusReview submitReview({
    required String targetId,
    required String targetType,
    required String targetCategory,
    required int rating,
    String? comment,
    Map<String, bool>? tags,
    String authorAlias = 'Estudiante Sancarlista',
    String? authorCarrera,
    bool authorIsVerified = true,
  }) =>
      _cache.submitReview(
        targetId: targetId,
        targetType: targetType,
        targetCategory: targetCategory,
        rating: rating,
        comment: comment,
        tags: tags,
        authorAlias: authorAlias,
        authorCarrera: authorCarrera,
        authorIsVerified: authorIsVerified,
      );

  @override
  void toggleLikeReview(String targetId, String reviewId) =>
      _cache.toggleLikeReview(targetId, reviewId);
}
```

Inyéctalo al crear el controlador:

```dart
final controller = UsacCampusMapController(
  communityRepository: MiBackendCommunityRepository(),
);
```

---

## 2. Modo Claro y Modo Oscuro Automático

`UsacMapTheme` provee un tema oscuro de alto contraste y detección automática desde el `Brightness` del sistema:

```dart
final brightness = Theme.of(context).brightness;
final mapTheme = UsacMapTheme.fromBrightness(brightness).copyWith(
  tileSources: misFuentesDeTeselas,
);
```

---

## 3. Pines Patrocinados, Tarjetas y Contenido en `PoiDetailSheet`

```dart
UsacCampusMap(
  controller: _controller,
  theme: mapTheme,
  customMapLayers: [
    MarkerLayer(
      markers: [
        Marker(
          point: const LatLng(14.5877, -90.5532),
          width: 40,
          height: 40,
          child: const Icon(Icons.local_cafe, color: Colors.amber),
        ),
      ],
    ),
  ],
  detailSheetFooterBuilder: (context, building, poi) {
    if (building?.category == 'cafeterias') {
      return Card(
        child: ListTile(
          title: const Text('Menú del día / Promoción'),
          subtitle: const Text('Espacio comercial extensible'),
          trailing: const Icon(Icons.open_in_new),
          onTap: () {},
        ),
      );
    }
    return null;
  },
);
```

---

## 4. Paywall / Control de Funciones PRO (`featureGate`)

Usa `CampusMapFeatures` para restringir funciones premium sin modificar el código de la librería:

```dart
UsacCampusMap(
  controller: _controller,
  featureGate: (featureId) {
    if (usuarioEsPro) return true;
    return featureId != CampusMapFeatures.offlinePrecache &&
        featureId != CampusMapFeatures.arView;
  },
  onFeatureGateBlocked: (featureId) {
    // Abrir modal de suscripción PRO en tu app cliente
    mostrarPaywall(context, featureId: featureId);
  },
);
```

Identificadores disponibles en `CampusMapFeatures`:
* `CampusMapFeatures.offlinePrecache`
* `CampusMapFeatures.arView`
* `CampusMapFeatures.vehicleRouting`
* `CampusMapFeatures.coveredRouting`
* `CampusMapFeatures.accessibleRouting`
