import 'package:flutter/material.dart';
import 'package:movie_memoir/theme/app_theme.dart';

/// Interactive or read-only 1–5 star rating widget.
class RatingWidget extends StatelessWidget {
  const RatingWidget({
    super.key,
    required this.rating,
    this.onRatingChanged,
    this.starSize = 22,
    this.showValueLabel = false,
  });

  final double rating;
  final ValueChanged<double>? onRatingChanged;
  final double starSize;
  final bool showValueLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...List.generate(5, (index) {
          final starValue = index + 1.0;
          final isFilled = rating >= starValue;
          final isHalf = !isFilled && rating >= starValue - 0.5;

          final icon = Icon(
            isFilled
                ? Icons.star_rounded
                : isHalf
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
            color: isFilled || isHalf ? AppColors.gold : AppColors.muted,
            size: starSize,
          );

          if (onRatingChanged == null) {
            return Padding(
              padding: const EdgeInsets.only(right: 2),
              child: icon,
            );
          }

          return GestureDetector(
            onTap: () => onRatingChanged!(starValue),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
              child: icon,
            ),
          );
        }),
        if (showValueLabel) ...[
          const SizedBox(width: 6),
          Text(
            rating.toStringAsFixed(1),
            style: const TextStyle(
              color: AppColors.goldBright,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
        ],
      ],
    );
  }
}
