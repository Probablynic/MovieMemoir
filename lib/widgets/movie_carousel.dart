import 'package:flutter/material.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/movie_card.dart';
import 'package:provider/provider.dart';

/// Horizontal scrollable carousel of movie posters with section title and optional action.
class MovieCarousel extends StatelessWidget {
  const MovieCarousel({
    super.key,
    required this.title,
    required this.movies,
    required this.onMovieTap,
    this.subtitle,
    this.actionLabel,
    this.onActionTap,
    this.height = 258,
  });

  final String title;
  final String? subtitle;
  final List<Movie> movies;
  final ValueChanged<Movie> onMovieTap;
  final String? actionLabel;
  final VoidCallback? onActionTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (movies.isEmpty) return const SizedBox.shrink();
    final movieProvider = context.watch<MovieProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (actionLabel != null && onActionTap != null)
                TextButton(
                  onPressed: onActionTap,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.gold,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        actionLabel!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.chevron_right_rounded, size: 16),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: movies.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final movie = movies[index];
              return MovieCard(
                movie: movie,
                statusOverride: movieProvider.movieStatusFor(movie.tmdbId),
                personalRatingOverride:
                    movieProvider.personalRatingFor(movie.tmdbId),
                onTap: () => onMovieTap(movie),
              );
            },
          ),
        ),
      ],
    );
  }
}
