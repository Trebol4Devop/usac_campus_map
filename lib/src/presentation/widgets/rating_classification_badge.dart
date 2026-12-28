import 'package:flutter/material.dart';
import '../../models/rating_classification.dart';
import '../themes/usac_map_theme.dart';

/// Badge visual limpio sin contenedores de color para mostrar la clasificación
/// y etiquetas de evaluación según la categoría del lugar.
class RatingClassificationBadge extends StatelessWidget {
  final double averageRating;
  final RatingClassificationConfig config;
  final bool showDescription;
  final bool compact;
  final Map<String, int>? tagsSummary;
  final UsacMapTheme? theme;

  const RatingClassificationBadge({
    super.key,
    required this.averageRating,
    required this.config,
    this.showDescription = true,
    this.compact = false,
    this.tagsSummary,
    this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final tier = config.resolveTier(averageRating);
    if (tier == null) return const SizedBox.shrink();

    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7.0,
            height: 7.0,
            decoration: BoxDecoration(
              color: tier.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5.0),
          Flexible(
            child: Text(
              tier.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tier.color,
                fontWeight: FontWeight.w600,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10.0,
                height: 10.0,
                decoration: BoxDecoration(
                  color: tier.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            tier.label,
                            style: TextStyle(
                              fontSize: 15.0,
                              fontWeight: FontWeight.bold,
                              color: tier.color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        Text(
                          averageRating > 0
                              ? averageRating.toStringAsFixed(1)
                              : 'S/C',
                          style: TextStyle(
                            color: tier.color,
                            fontSize: 13.0,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    if (showDescription && tier.description.isNotEmpty) ...[
                      const SizedBox(height: 2.0),
                      Text(
                        tier.description,
                        style: TextStyle(
                          fontSize: 12.0,
                          color:
                              theme?.textSecondaryColor ?? Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (tagsSummary != null && tagsSummary!.isNotEmpty) ...[
            const SizedBox(height: 8.0),
            Wrap(
              spacing: 10.0,
              runSpacing: 4.0,
              children: tagsSummary!.entries
                  .where((e) => e.value > 0)
                  .map((e) {
                final label = config.getTagLabel(e.key);
                return Text(
                  '$label · ${e.value}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: tier.color,
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
