import 'package:flutter/material.dart';

import '../../engine/campus_community_repository.dart';
import '../../models/campus_review.dart';
import '../../models/rating_classification.dart';
import '../themes/campus_ui_icons.dart';
import '../themes/usac_map_theme.dart';
import 'map/campus_responsive.dart';
import 'rating_classification_badge.dart';

/// Vista de reseñas y calificaciones con esquema de clasificación y tags personalizables.
class CommunityReviewsView extends StatefulWidget {
  final String targetId;
  final String targetName;
  final String targetType; // 'building' o 'poi'
  final String targetCategory;
  final UsacMapTheme theme;
  final CampusCommunityRepository? repository;
  final RatingClassificationConfig? classificationConfig;

  const CommunityReviewsView({
    super.key,
    required this.targetId,
    required this.targetName,
    this.targetType = 'building',
    this.targetCategory = 'general',
    this.theme = const UsacMapTheme(),
    this.repository,
    this.classificationConfig,
  });

  @override
  State<CommunityReviewsView> createState() => _CommunityReviewsViewState();
}

class _CommunityReviewsViewState extends State<CommunityReviewsView> {
  late CampusCommunityRepository _repo;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? CampusCommunityRepository.instance;
    _refreshFromBackend();
  }

  @override
  void didUpdateWidget(covariant CommunityReviewsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextRepo = widget.repository ?? CampusCommunityRepository.instance;
    if (!identical(nextRepo, _repo) || widget.targetId != oldWidget.targetId) {
      _repo = nextRepo;
      _refreshFromBackend();
    }
  }

  Future<void> _refreshFromBackend() async {
    try {
      await _repo.refreshTarget(widget.targetId);
      if (mounted) {
        setState(() {});
      }
    } catch (_) {}
  }

  RatingClassificationConfig get _classification =>
      widget.classificationConfig ??
      _repo.getClassification(widget.targetCategory);

  void _openReviewModal() {
    int selectedRating = 5;
    final aliasController = TextEditingController();
    final careerController = TextEditingController();
    final commentController = TextEditingController();

    final availableTags = _classification.availableTags;
    final tags = <String, bool>{
      for (final t in availableTags) t: true,
    };
    final radius = widget.theme.controlBorderRadius;
    final isWide = MediaQuery.sizeOf(context).width >= 640.0;

    showCampusAdaptivePanel<void>(
      context: context,
      theme: widget.theme,
      dialogMaxWidth: 460.0,
      dialogMaxHeight: 600.0,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final borderColor = widget.theme.borderColor;
            final inputStyle = TextStyle(color: widget.theme.textPrimaryColor);

            return SingleChildScrollView(
              padding: const EdgeInsets.all(18.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isWide)
                    Center(
                      child: Container(
                        width: 36.0,
                        height: 3.0,
                        margin: const EdgeInsets.only(bottom: 12.0),
                        decoration: BoxDecoration(
                          color: borderColor,
                          borderRadius: BorderRadius.circular(2.0),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                    Expanded(
                      child: Text(
                        'Calificar',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: widget.theme.textPrimaryColor,
                        ),
                      ),
                    ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Cerrar',
                        icon: Icon(
                          CampusUiIcons.close,
                          size: 18.0,
                          color: widget.theme.textPrimaryColor,
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10.0),
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(5, (index) {
                        final star = index + 1;
                        return IconButton(
                          iconSize: 32.0,
                          icon: Icon(
                            star <= selectedRating
                                ? CampusUiIcons.starFilled
                                : CampusUiIcons.starOutline,
                            color: Colors.amber.shade700,
                          ),
                          onPressed: () {
                            setModalState(() => selectedRating = star);
                          },
                        );
                      }),
                    ),
                  ),
                  if (availableTags.isNotEmpty) ...[
                    const SizedBox(height: 10.0),
                    Text(
                      _classification.title.isNotEmpty
                          ? _classification.title
                          : 'Condiciones observadas:',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.0,
                        color: widget.theme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    Wrap(
                      spacing: 6.0,
                      runSpacing: 6.0,
                      children: availableTags.map((tagKey) {
                        final label = _classification.getTagLabel(tagKey);
                        final active = tags[tagKey] ?? false;
                        return FilterChip(
                          label: Text(
                            label,
                            style: TextStyle(
                              fontSize: 12.0,
                              color: widget.theme.textPrimaryColor,
                            ),
                          ),
                          backgroundColor: widget.theme.surfaceMutedColor,
                          selected: active,
                          selectedColor: widget.theme.accentColor
                              .withValues(alpha: 0.25),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(radius),
                            side: BorderSide(color: borderColor),
                          ),
                          onSelected: (v) {
                            setModalState(() => tags[tagKey] = v);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 14.0),
                  TextField(
                    controller: aliasController,
                    style: inputStyle,
                    decoration: InputDecoration(
                      hintText: 'Alias (opcional)',
                      hintStyle: widget.theme.subtitleTextStyle,
                      filled: true,
                      fillColor: widget.theme.surfaceMutedColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radius),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radius),
                        borderSide: BorderSide.none,
                      ),
                      isDense: true,
                      prefixIcon: Icon(
                        CampusUiIcons.user,
                        size: 18.0,
                        color: widget.theme.textSecondaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  TextField(
                    controller: careerController,
                    style: inputStyle,
                    decoration: InputDecoration(
                      hintText: 'Facultad (opcional)',
                      hintStyle: widget.theme.subtitleTextStyle,
                      filled: true,
                      fillColor: widget.theme.surfaceMutedColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radius),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radius),
                        borderSide: BorderSide.none,
                      ),
                      isDense: true,
                      prefixIcon: Icon(
                        CampusUiIcons.school,
                        size: 18.0,
                        color: widget.theme.textSecondaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  TextField(
                    controller: commentController,
                    style: inputStyle,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Escribe un comentario...',
                      hintStyle: widget.theme.subtitleTextStyle,
                      filled: true,
                      fillColor: widget.theme.surfaceMutedColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radius),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radius),
                        borderSide: BorderSide.none,
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 16.0),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: widget.theme.primaryColor,
                      foregroundColor: widget.theme.onPrimaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 13.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(radius),
                      ),
                    ),
                    onPressed: () async {
                      await _repo.submitReviewAsync(
                        targetId: widget.targetId,
                        targetType: widget.targetType,
                        targetCategory: widget.targetCategory,
                        rating: selectedRating,
                        comment: commentController.text,
                        tags: tags,
                        authorAlias: aliasController.text.trim().isNotEmpty
                            ? aliasController.text.trim()
                            : 'Estudiante USAC',
                        authorCarrera: careerController.text.trim().isNotEmpty
                            ? careerController.text.trim()
                            : null,
                        authorIsVerified: true,
                      );
                      if (modalCtx.mounted) {
                        Navigator.of(modalCtx).pop();
                      }
                      if (mounted) {
                        setState(() {});
                      }
                    },
                    child: const Text(
                      'Publicar',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      aliasController.dispose();
      careerController.dispose();
      commentController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final aggregate = _repo.getAggregate(
      widget.targetId,
      category: widget.targetCategory,
    );
    final reviews = _repo.getReviews(widget.targetId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (aggregate.totalReviews > 0)
          if (_classification.tiers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: RatingClassificationBadge(
                averageRating: aggregate.averageRating,
                config: _classification,
                tagsSummary: aggregate.tagsSummary,
                theme: widget.theme,
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Row(
                children: [
                  Text(
                    aggregate.averageRating.toStringAsFixed(1),
                    style: TextStyle(
                      fontSize: 24.0,
                      fontWeight: FontWeight.bold,
                      color: widget.theme.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: List.generate(5, (i) {
                          return Icon(
                            i < aggregate.averageRating.round()
                                ? CampusUiIcons.starFilled
                                : CampusUiIcons.starOutline,
                            size: 14.0,
                            color: Colors.amber.shade700,
                          );
                        }),
                      ),
                      const SizedBox(height: 2.0),
                      Text(
                        '${aggregate.totalReviews} ${aggregate.totalReviews == 1 ? "reseña" : "reseñas"}',
                        style: widget.theme.subtitleTextStyle,
                      ),
                    ],
                  ),
                ],
              ),
            ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: widget.theme.primaryColor,
              padding: const EdgeInsets.symmetric(
                vertical: 6.0,
                horizontal: 4.0,
              ),
            ),
            icon: const Icon(CampusUiIcons.pencilSimple, size: 16.0),
            label: const Text(
              'Calificar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: _openReviewModal,
          ),
        ),
        const SizedBox(height: 10.0),
        if (reviews.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20.0),
            child: Center(
              child: Text(
                'Sin reseñas',
                textAlign: TextAlign.center,
                style: widget.theme.subtitleTextStyle.copyWith(fontSize: 13.0),
              ),
            ),
          )
        else
          ...reviews.map((rev) => _buildReviewCard(rev)),
      ],
    );
  }

  Widget _buildReviewCard(CampusReview review) {
    final isLiked = _repo.isReviewLiked(review.id);

    return Container(
      padding: const EdgeInsets.only(top: 12.0),
      margin: const EdgeInsets.only(top: 10.0),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: widget.theme.borderColor.withValues(alpha: 0.45),
            width: 0.8,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          review.authorAlias,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.0,
                            color: widget.theme.textPrimaryColor,
                          ),
                        ),
                      ),
                      if (review.authorIsVerified) ...[
                        const SizedBox(width: 4.0),
                        Icon(
                          CampusUiIcons.checkCircle,
                          size: 14.0,
                          color: widget.theme.primaryColor,
                        ),
                      ],
                    ],
                  ),
                  if (review.authorCarrera != null)
                    Text(
                      review.authorCarrera!,
                      style: widget.theme.subtitleTextStyle.copyWith(
                        fontSize: 11.0,
                      ),
                    ),
                ],
              ),
            ),
            Row(
              children: List.generate(5, (i) {
                return Icon(
                  i < review.rating
                      ? CampusUiIcons.starFilled
                      : CampusUiIcons.starOutline,
                  size: 14.0,
                  color: Colors.amber.shade700,
                );
              }),
            ),
          ],
        ),
        if (review.comment != null && review.comment!.isNotEmpty) ...[
          const SizedBox(height: 6.0),
          Text(
            review.comment!,
            style: TextStyle(
              fontSize: 13.0,
              height: 1.3,
              color: widget.theme.textPrimaryColor,
            ),
          ),
        ],
        if (review.tags.isNotEmpty) ...[
          const SizedBox(height: 6.0),
          Wrap(
            spacing: 10.0,
            runSpacing: 4.0,
            children: review.tags.entries.where((e) => e.value).map((e) {
              final label = _classification.getTagLabel(e.key);
              return Text(
                label,
                style: TextStyle(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w600,
                  color: widget.theme.textSecondaryColor,
                ),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 6.0),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${review.createdAt.day}/${review.createdAt.month}/${review.createdAt.year}',
              style: widget.theme.subtitleTextStyle.copyWith(fontSize: 11.0),
            ),
            InkWell(
              onTap: () async {
                await _repo.toggleLikeReviewAsync(
                  widget.targetId,
                  review.id,
                );
                if (mounted) {
                  setState(() {});
                }
              },
              borderRadius: BorderRadius.circular(4.0),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6.0,
                  vertical: 2.0,
                ),
                child: Row(
                  children: [
                    Icon(
                      CampusUiIcons.thumbsUp,
                      size: 13.0,
                      color: isLiked
                          ? widget.theme.primaryColor
                          : widget.theme.textSecondaryColor,
                    ),
                    const SizedBox(width: 4.0),
                    Text(
                      '${review.likesCount}',
                      style: TextStyle(
                        fontSize: 11.0,
                        fontWeight:
                            isLiked ? FontWeight.bold : FontWeight.normal,
                        color: isLiked
                            ? widget.theme.primaryColor
                            : widget.theme.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    ),
    );
  }
}
