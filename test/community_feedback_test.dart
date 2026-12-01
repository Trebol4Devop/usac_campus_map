import 'package:flutter/material.dart' hide NavigationMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:usac_campus_map/usac_campus_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const buildingA = CampusBuilding(
    id: 't-3',
    name: 'Edificio T-3',
    code: 'T-3',
    category: 'faculty',
    center: LatLng(14.5865, -90.5520),
    polygon: [
      LatLng(14.5864, -90.5521),
      LatLng(14.5866, -90.5521),
      LatLng(14.5866, -90.5519),
      LatLng(14.5864, -90.5519),
    ],
    floorsCount: 3,
  );

  const testPoi = CampusPoi(
    id: 'sanitario-t3-n1',
    buildingId: 't-3',
    name: 'Sanitarios Hombres Nivel 1',
    code: 'BAÑ-T3-1',
    category: 'sanitarios',
    floorLevel: 1,
    location: LatLng(14.5865, -90.5520),
  );

  group('UsacCampusMapController Heading State', () {
    test('Follows user heading state is configurable', () {
      final controller = UsacCampusMapController();
      expect(controller.followUserHeading, isFalse);

      controller.setFollowUserHeading(true);
      expect(controller.followUserHeading, isTrue);

      controller.dispose();
    });
  });

  group('RatingClassificationConfig & Custom Rating Classifications', () {
    test('Resolves default sanitarios classification correctly across thresholds', () {
      final config = RatingClassificationConfig.defaultSanitarios();

      final tier5 = config.resolveTier(4.8);
      expect(tier5?.code, equals('excelente'));
      expect(tier5?.label, equals('Excelente'));
      expect(tier5?.emoji, equals('✨'));

      final tier4 = config.resolveTier(4.0);
      expect(tier4?.code, equals('muy_bueno'));
      expect(tier4?.label, equals('Muy Bueno'));

      final tier3 = config.resolveTier(3.2);
      expect(tier3?.code, equals('aceptable'));

      final tier2 = config.resolveTier(2.5);
      expect(tier2?.code, equals('regular'));

      final tier1 = config.resolveTier(1.2);
      expect(tier1?.code, equals('deficiente'));
    });

    test('Allows registering completely custom classification tiers and tags', () {
      final repo = CampusCommunityRepository.isolated();

      // Cliente define un esquema para 'cafeterias'
      repo.registerClassification(
        const RatingClassificationConfig(
          category: 'cafeterias',
          title: 'Evaluación Gastronómica',
          tiers: [
            RatingTierItem(
              code: 'cinco_estrellas',
              label: 'Exquisito',
              emoji: '🍽️',
              colorHex: 0xFF10B981,
              description: 'Calidad sobresaliente y excelente higiene.',
              minRating: 4.5,
            ),
            RatingTierItem(
              code: 'buen_sabor',
              label: 'Recomendable',
              emoji: '🥪',
              colorHex: 0xFF3B82F6,
              description: 'Buen precio y sabor.',
              minRating: 3.0,
            ),
            RatingTierItem(
              code: 'basico',
              label: 'Económico',
              emoji: '🥤',
              colorHex: 0xFFF59E0B,
              description: 'Para salir de apuros.',
              minRating: 0.0,
            ),
          ],
          availableTags: ['fast_service', 'card_payment', 'cheap_combos'],
          tagLabels: {
            'fast_service': '⚡ Servicio Rápido',
            'card_payment': '💳 Acepta Tarjeta',
            'cheap_combos': '💰 Combos Económicos',
          },
        ),
      );

      final retrieved = repo.getClassification('cafeterias');
      expect(retrieved.title, equals('Evaluación Gastronómica'));
      expect(retrieved.resolveTier(4.8)?.label, equals('Exquisito'));
      expect(retrieved.resolveTier(4.8)?.emoji, equals('🍽️'));
      expect(retrieved.getTagLabel('fast_service'), equals('⚡ Servicio Rápido'));
    });
  });

  group('CampusCommunityRepository In-Memory Logic', () {
    late CampusCommunityRepository repo;

    setUp(() {
      repo = CampusCommunityRepository.isolated();
    });

    test('Retrieves initial mock aggregates and reviews for T-3 and Sanitarios',
        () {
      final t3Aggr = repo.getAggregate('t-3', category: 'faculty');
      expect(t3Aggr.totalReviews, greaterThanOrEqualTo(3));
      expect(t3Aggr.averageRating, greaterThanOrEqualTo(4.0));

      final sanAggr =
          repo.getAggregate('sanitario-t3-n1', category: 'sanitarios');
      expect(sanAggr.totalReviews, greaterThanOrEqualTo(2));
      expect(sanAggr.averageRating, greaterThanOrEqualTo(4.5));
      expect(sanAggr.classificationCode, equals('excelente'));
    });

    test('Submitting a review recalculates aggregate rating and tag summary',
        () {
      final newRev = repo.submitReview(
        targetId: 'sanitario-t3-n1',
        targetType: 'poi',
        targetCategory: 'sanitarios',
        rating: 5,
        comment: 'Excelente limpieza matutina',
        tags: const {
          'has_water': true,
          'has_paper': true,
          'has_soap': true,
          'door_locks': true,
          'is_clean': true,
        },
        authorAlias: 'IngQuimica2026',
      );

      expect(newRev.authorAlias, equals('IngQuimica2026'));
      expect(newRev.rating, equals(5));

      final updatedAggr =
          repo.getAggregate('sanitario-t3-n1', category: 'sanitarios');
      expect(updatedAggr.totalReviews, equals(3));
      expect(updatedAggr.tagsSummary['has_water'], equals(3));
    });

    test('Liking a review toggles likes count up and down', () {
      final reviews = repo.getReviews('t-3');
      final firstRev = reviews.first;
      final initialLikes = firstRev.likesCount;

      expect(repo.isReviewLiked(firstRev.id), isFalse);
      repo.toggleLikeReview('t-3', firstRev.id);
      expect(repo.isReviewLiked(firstRev.id), isTrue);
      expect(repo.getReviews('t-3').first.likesCount, equals(initialLikes + 1));

      repo.toggleLikeReview('t-3', firstRev.id);
      expect(repo.isReviewLiked(firstRev.id), isFalse);
      expect(repo.getReviews('t-3').first.likesCount, equals(initialLikes));
    });

    test('isolated(seedMockData: false) starts completely empty', () {
      final emptyRepo =
          InMemoryCampusCommunityRepository.isolated(seedMockData: false);
      expect(emptyRepo.getReviews('t-3'), isEmpty);
      expect(emptyRepo.getAggregate('t-3').totalReviews, equals(0));
    });

    test('supports custom CampusCommunityRepository backend subclasses',
        () async {
      final customRepo = _FakeRemoteCommunityRepository();
      expect(customRepo.getReviews('t-3'), isEmpty);

      await customRepo.refreshTarget('t-3');
      expect(customRepo.refreshCalls, equals(1));
      expect(customRepo.getReviews('t-3'), hasLength(1));

      final created = await customRepo.submitReviewAsync(
        targetId: 't-3',
        targetType: 'building',
        targetCategory: 'faculty',
        rating: 5,
        comment: 'Desde backend remoto',
      );
      expect(created.comment, equals('Desde backend remoto'));
      expect(customRepo.getAggregate('t-3').totalReviews, equals(2));
    });
  });

  group('Presentation Widgets (Reviews & PoiDetailSheet)', () {
    testWidgets('RatingClassificationBadge renders emoji and tags correctly',
        (tester) async {
      final config = RatingClassificationConfig.defaultSanitarios();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RatingClassificationBadge(
              averageRating: 4.8,
              config: config,
              tagsSummary: const {'has_water': 5, 'has_paper': 4},
            ),
          ),
        ),
      );

      expect(find.text('✨'), findsOneWidget);
      expect(find.text('Excelente'), findsOneWidget);
      expect(find.text('💧 Agua corriente · 5'), findsOneWidget);
      expect(find.text('🧻 Papel higiénico · 4'), findsOneWidget);
    });

    testWidgets('PoiDetailSheet displays tabs and allows switching to reviews',
        (tester) async {
      final repo = CampusCommunityRepository.isolated();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PoiDetailSheet(
              building: buildingA,
              currentFloor: 1,
              communityRepository: repo,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check header and tabs
      expect(find.text('Edificio T-3'), findsOneWidget);
      expect(find.text('Detalles'), findsOneWidget);
      expect(find.textContaining('Reseñas'), findsOneWidget);
      expect(find.textContaining('Foro'), findsNothing);

      // Switch to Reseñas tab
      await tester.tap(find.textContaining('Reseñas'));
      await tester.pumpAndSettle();

      expect(find.text('Calificar'), findsOneWidget);
      expect(find.text('IngSistemas2025'), findsOneWidget);
    });

    testWidgets('PoiDetailSheet renders classification badge when POI has classification',
        (tester) async {
      final repo = CampusCommunityRepository.isolated();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PoiDetailSheet(
              poi: testPoi,
              currentFloor: 1,
              communityRepository: repo,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Sanitarios Hombres Nivel 1'), findsOneWidget);
      expect(find.text('✨'), findsOneWidget);
      expect(find.text('Excelente'), findsOneWidget);
    });
  });
}

class _FakeRemoteCommunityRepository extends CampusCommunityRepository {
  final InMemoryCampusCommunityRepository _delegate =
      InMemoryCampusCommunityRepository.isolated(seedMockData: false);
  final Map<String, List<CampusReview>> _syncedRemote = {};
  int refreshCalls = 0;

  _FakeRemoteCommunityRepository() : super.base();

  @override
  Future<void> refreshTarget(String targetId) async {
    refreshCalls++;
    _syncedRemote.putIfAbsent(
      targetId,
      () => [
        CampusReview(
          id: 'remote_1',
          targetId: targetId,
          targetType: 'building',
          targetCategory: 'faculty',
          userId: 'remote_user_1',
          authorAlias: 'RemotoUSAC',
          rating: 4,
          comment: 'Sincronizada',
          createdAt: DateTime(2026, 11, 30),
        ),
      ],
    );
  }

  @override
  CampusRatingAggregate getAggregate(String targetId, {String? category}) {
    final all = getReviews(targetId);
    if (all.isEmpty) {
      return _delegate.getAggregate(targetId, category: category);
    }
    final avg =
        all.fold<int>(0, (acc, r) => acc + r.rating) / all.length;
    return CampusRatingAggregate(
      targetId: targetId,
      averageRating: avg,
      totalReviews: all.length,
    );
  }

  @override
  RatingClassificationConfig getClassification(String category) =>
      _delegate.getClassification(category);

  @override
  List<CampusReview> getReviews(String targetId) => [
        ..._delegate.getReviews(targetId),
        ...(_syncedRemote[targetId] ?? const []),
      ];

  @override
  bool isReviewLiked(String reviewId) => _delegate.isReviewLiked(reviewId);

  @override
  void registerClassification(RatingClassificationConfig config) =>
      _delegate.registerClassification(config);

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
      _delegate.submitReview(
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
      _delegate.toggleLikeReview(targetId, reviewId);
}
