import 'package:flutter/material.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/movie_poster_image.dart';

/// Reusable cinematic poster card displaying poster, rating/status badge, title, and year.
class MovieCard extends StatelessWidget {
  const MovieCard({
    super.key,
    required this.movie,
    required this.onTap,
    this.statusOverride,
    this.personalRatingOverride,
    this.width = 136,
    this.posterHeight = 200,
    this.expandToFill = false,
  });

  final Movie movie;
  final VoidCallback onTap;
  final String? statusOverride;
  final double? personalRatingOverride;
  final double width;
  final double posterHeight;
  final bool expandToFill;

  @override
  Widget build(BuildContext context) {
    final status = statusOverride ?? movie.watchlistStatus;
    final personalRating = personalRatingOverride ?? movie.personalRating;

    final posterWidget = Stack(
      fit: expandToFill ? StackFit.expand : StackFit.loose,
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: MoviePosterImage(
            imageUrl: movie.posterUrl,
            title: movie.title,
            width: expandToFill ? double.infinity : width,
            height: expandToFill ? double.infinity : posterHeight,
            borderRadius: 13,
          ),
        ),
        if (movie.voteAverage > 0)
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xCC0A0A0F),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.star_rounded,
                    color: AppColors.gold,
                    size: 13,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    movie.voteAverage.toStringAsFixed(1),
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (status != null)
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: status == Movie.statusWatched
                    ? AppColors.emerald.withValues(alpha: 0.92)
                    : AppColors.gold.withValues(alpha: 0.94),
                shape: BoxShape.circle,
              ),
              child: Icon(
                status == Movie.statusWatched
                    ? Icons.check_rounded
                    : Icons.bookmark_rounded,
                size: 12,
                color: AppColors.obsidian,
              ),
            ),
          ),
        if (personalRating != null)
          Positioned(
            bottom: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xD913131B),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.gold),
              ),
              child: Text(
                '★ ${personalRating.toStringAsFixed(1)}',
                style: const TextStyle(
                  color: AppColors.goldBright,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: expandToFill ? null : width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (expandToFill) Expanded(child: posterWidget) else posterWidget,
            const SizedBox(height: 8),
            Text(
              movie.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ivory,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              movie.genres.isNotEmpty
                  ? '${movie.releaseYear} · ${movie.genres.first}'
                  : movie.releaseYear,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
