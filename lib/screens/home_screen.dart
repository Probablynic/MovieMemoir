import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/providers/diary_provider.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/providers/profile_provider.dart';
import 'package:movie_memoir/screens/add_diary_screen.dart';
import 'package:movie_memoir/screens/movie_details_screen.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/app_feedback.dart';
import 'package:movie_memoir/widgets/auth_dialog.dart';
import 'package:movie_memoir/widgets/empty_state_widget.dart';
import 'package:movie_memoir/widgets/movie_carousel.dart';
import 'package:movie_memoir/widgets/movie_poster_image.dart';
import 'package:movie_memoir/widgets/rating_widget.dart';
import 'package:provider/provider.dart';

/// Personalized cinematic dashboard for MovieMemoir.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onNavigateToTab,
  });

  final ValueChanged<int> onNavigateToTab;

  @override
  Widget build(BuildContext context) {
    final movieProvider = context.watch<MovieProvider>();
    final diaryProvider = context.watch<DiaryProvider>();
    final profileProvider = context.watch<ProfileProvider>();

    final featured = movieProvider.featuredMovie;
    final recentWatched = movieProvider.watchedMovies.take(10).toList();
    final watchlistPreview = movieProvider.wantToWatchMovies.take(10).toList();
    final recentDiary = diaryProvider.recentEntries;

    return Scaffold(
      body: RefreshIndicator(
        color: AppColors.gold,
        backgroundColor: AppColors.charcoal,
        onRefresh: () async {
          await Future.wait([
            movieProvider.refreshHome(),
            movieProvider.refreshLibrary(forceRemoteSync: true),
            diaryProvider.loadEntries(
              forceRemoteSync: true,
              showLoading: false,
            ),
            profileProvider.refreshProfileFromFirestore(),
          ]);
        },
        child: CustomScrollView(
          slivers: [
            // Header with greeting and user profile avatar
            SliverToBoxAdapter(
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _greetingText(),
                              style: const TextStyle(
                                color: AppColors.gold,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Welcome back, ${profileProvider.username}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: () => onNavigateToTab(4),
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.gold, width: 1.6),
                            color: AppColors.cardSurface,
                          ),
                          child: ClipOval(
                            child: profileProvider.avatarPath != null
                                ? LocalPhotoImage(
                                    path: profileProvider.avatarPath!,
                                    width: 46,
                                    height: 46,
                                    borderRadius: 23,
                                  )
                                : Center(
                                    child: Text(
                                      profileProvider.username.isNotEmpty
                                          ? profileProvider.username[0]
                                              .toUpperCase()
                                          : 'M',
                                      style: const TextStyle(
                                        color: AppColors.goldBright,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 18,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Featured Movie Banner
            if (movieProvider.isLoadingHome && featured == null)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.gold),
                  ),
                ),
              )
            else if (featured != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  child: _FeaturedBanner(
                    movie: featured,
                    status: movieProvider.movieStatusFor(featured.tmdbId),
                    onDetailsTap: () => _openDetails(context, featured),
                    onWatchlistTap: () async {
                      final authenticated =
                          await AuthPromptHelper.ensureAuthenticated(context);
                      if (!authenticated || !context.mounted) return;
                      try {
                        final status =
                            movieProvider.movieStatusFor(featured.tmdbId);
                        if (status == Movie.statusWantToWatch) {
                          await movieProvider
                              .removeFromWatchlist(featured.tmdbId);
                          if (!context.mounted) return;
                          AppFeedback.showSuccess(
                            context,
                            'Movie removed from your watchlist!',
                          );
                        } else {
                          await movieProvider.addToWatchlist(featured);
                          if (!context.mounted) return;
                          AppFeedback.showSuccess(
                            context,
                            'Movie added to your watchlist!',
                          );
                        }
                      } on FirebaseException catch (e, st) {
                        debugPrint('Firestore home watchlist toggle error: $e\n$st');
                        if (!context.mounted) return;
                        AppFeedback.showError(
                          context,
                          AuthPromptHelper.friendlyFirestoreError(e),
                        );
                      } catch (e, st) {
                        debugPrint('Home watchlist toggle error: $e\n$st');
                        if (!context.mounted) return;
                        AppFeedback.showError(
                          context,
                          'Something went wrong. Please try again.',
                        );
                      }
                    },
                  ),
                ),
              )
            else if (movieProvider.errorMessage != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  child: EmptyStateWidget(
                    icon: Icons.cloud_off_rounded,
                    title: 'TMDB Catalog Unavailable',
                    message: movieProvider.errorMessage!,
                    actionLabel: 'Retry',
                    onAction: () => movieProvider.refreshHome(),
                  ),
                ),
              ),

            // Movie-watching statistics
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: _StatsStrip(
                  watchedCount: movieProvider.watchedCount,
                  watchlistCount: movieProvider.wantToWatchCount,
                  diaryCount: diaryProvider.totalEntries,
                  averageRating: diaryProvider.averageRating,
                  onTapLibrary: () => onNavigateToTab(2),
                  onTapDiary: () => onNavigateToTab(3),
                ),
              ),
            ),

            // Trending Movies
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: MovieCarousel(
                  title: 'Trending Now',
                  subtitle: 'Curated cinema highlights this week',
                  movies: movieProvider.trendingMovies,
                  actionLabel: 'Explore',
                  onActionTap: () => onNavigateToTab(1),
                  onMovieTap: (movie) => _openDetails(context, movie),
                ),
              ),
            ),

            // Recently Watched Movies
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: recentWatched.isNotEmpty
                    ? MovieCarousel(
                        title: 'Recently Watched',
                        subtitle: 'Your latest completed screenings',
                        movies: recentWatched,
                        actionLabel: 'My List',
                        onActionTap: () => onNavigateToTab(2),
                        onMovieTap: (movie) => _openDetails(context, movie),
                      )
                    : _SectionPromptCard(
                        title: 'Recently Watched',
                        message:
                            'Movies you mark as watched will appear here for quick diary logging.',
                        buttonLabel: 'Discover Films',
                        icon: Icons.check_circle_outline_rounded,
                        onPressed: () => onNavigateToTab(1),
                      ),
              ),
            ),

            // My Watchlist Preview
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: watchlistPreview.isNotEmpty
                    ? MovieCarousel(
                        title: 'My Watchlist Preview',
                        subtitle: 'Up next in your personal queue',
                        movies: watchlistPreview,
                        actionLabel: 'See All',
                        onActionTap: () => onNavigateToTab(2),
                        onMovieTap: (movie) => _openDetails(context, movie),
                      )
                    : _SectionPromptCard(
                        title: 'My Watchlist',
                        message:
                            'Save upcoming movies and midnight must-watches to keep your queue organized.',
                        buttonLabel: 'Browse Popular',
                        icon: Icons.bookmark_add_outlined,
                        onPressed: () => onNavigateToTab(1),
                      ),
              ),
            ),

            // Continue Exploring
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: MovieCarousel(
                  title: 'Continue Exploring',
                  subtitle: 'Critically acclaimed & recommended cinema',
                  movies: movieProvider.recommendedMovies,
                  actionLabel: 'Discover',
                  onActionTap: () => onNavigateToTab(1),
                  onMovieTap: (movie) => _openDetails(context, movie),
                ),
              ),
            ),

            // Recently Added Diary Entries
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Recent Diary Memories',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        TextButton(
                          onPressed: () => onNavigateToTab(3),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.gold,
                          ),
                          child: const Text('Open Diary'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (recentDiary.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppColors.cardSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Your personal cinema journal awaits',
                              style: TextStyle(
                                color: AppColors.ivory,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Log how a film made you feel, give it a rating, and attach personal photos.',
                              style: TextStyle(
                                color: AppColors.slate,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: () async {
                                final authenticated =
                                    await AuthPromptHelper.ensureAuthenticated(
                                  context,
                                );
                                if (!authenticated || !context.mounted) return;
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const AddDiaryScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.edit_note_rounded, size: 18),
                              label: const Text('Write First Entry'),
                            ),
                          ],
                        ),
                      )
                    else
                      ...recentDiary.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _RecentDiaryTile(
                            entry: entry,
                            onTap: () => onNavigateToTab(3),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'MORNING MATINEE';
    if (hour < 17) return 'AFTERNOON FEATURE';
    return 'EVENING SCREENING';
  }

  void _openDetails(BuildContext context, Movie movie) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MovieDetailsScreen(movie: movie),
      ),
    );
  }
}

class _FeaturedBanner extends StatelessWidget {
  const _FeaturedBanner({
    required this.movie,
    required this.status,
    required this.onDetailsTap,
    required this.onWatchlistTap,
  });

  final Movie movie;
  final String? status;
  final VoidCallback onDetailsTap;
  final VoidCallback onWatchlistTap;

  @override
  Widget build(BuildContext context) {
    final inWatchlist = status == Movie.statusWantToWatch;
    return GestureDetector(
      onTap: onDetailsTap,
      child: Container(
        height: 256,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 20,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Stack(
            fit: StackFit.expand,
            children: [
              MoviePosterImage(
                imageUrl: movie.backdropUrl ?? movie.posterUrl,
                title: movie.title,
                borderRadius: 0,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x220A0A0F),
                      Color(0xAA0A0A0F),
                      Color(0xF20A0A0F),
                    ],
                    stops: [0.0, 0.48, 1.0],
                  ),
                ),
              ),
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xCC0A0A0F),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.6),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        size: 14,
                        color: AppColors.gold,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'FEATURED TONIGHT',
                        style: TextStyle(
                          color: AppColors.goldBright,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      movie.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.displayMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        movie.releaseYear,
                        ...movie.genres.take(2),
                        if (movie.voteAverage > 0)
                          '★ ${movie.voteAverage.toStringAsFixed(1)}',
                      ].join(' · '),
                      style: const TextStyle(
                        color: AppColors.slate,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: onDetailsTap,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                          icon: const Icon(Icons.info_outline_rounded, size: 17),
                          label: const Text('View Film'),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: onWatchlistTap,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: const Color(0xAA13131B),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            side: BorderSide(
                              color:
                                  inWatchlist ? AppColors.gold : AppColors.border,
                            ),
                            foregroundColor: inWatchlist
                                ? AppColors.goldBright
                                : AppColors.ivory,
                          ),
                          icon: Icon(
                            inWatchlist
                                ? Icons.bookmark_added_rounded
                                : Icons.bookmark_add_outlined,
                            size: 17,
                          ),
                          label: Text(inWatchlist ? 'Saved' : 'Watchlist'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsStrip extends StatelessWidget {
  const _StatsStrip({
    required this.watchedCount,
    required this.watchlistCount,
    required this.diaryCount,
    required this.averageRating,
    required this.onTapLibrary,
    required this.onTapDiary,
  });

  final int watchedCount;
  final int watchlistCount;
  final int diaryCount;
  final double averageRating;
  final VoidCallback onTapLibrary;
  final VoidCallback onTapDiary;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            label: 'Watched',
            value: '$watchedCount',
            icon: Icons.check_circle_outline_rounded,
            accent: AppColors.emerald,
            onTap: onTapLibrary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            label: 'Watchlist',
            value: '$watchlistCount',
            icon: Icons.bookmark_border_rounded,
            accent: AppColors.gold,
            onTap: onTapLibrary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            label: 'Diary',
            value: '$diaryCount',
            icon: Icons.auto_stories_outlined,
            accent: AppColors.amber,
            onTap: onTapDiary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            label: 'Avg ★',
            value: averageRating > 0 ? averageRating.toStringAsFixed(1) : '—',
            icon: Icons.star_border_rounded,
            accent: AppColors.goldBright,
            onTap: onTapDiary,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Icon(icon, color: accent, size: 18),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                color: AppColors.ivory,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionPromptCard extends StatelessWidget {
  const _SectionPromptCard({
    required this.title,
    required this.message,
    required this.buttonLabel,
    required this.icon,
    required this.onPressed,
  });

  final String title;
  final String message;
  final String buttonLabel;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.goldGlow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.gold),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    message,
                    style: const TextStyle(
                      color: AppColors.slate,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            TextButton(
              onPressed: onPressed,
              style: TextButton.styleFrom(foregroundColor: AppColors.gold),
              child: Text(buttonLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentDiaryTile extends StatelessWidget {
  const _RecentDiaryTile({
    required this.entry,
    required this.onTap,
  });

  final DiaryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mood = entry.moodInfo;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MoviePosterImage(
              imageUrl: entry.moviePosterUrl,
              title: entry.movieTitle,
              width: 54,
              height: 80,
              borderRadius: 10,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.movieTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ivory,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      Text(
                        DateFormat('MMM d').format(entry.watchDate),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      RatingWidget(rating: entry.rating, starSize: 15),
                      if (entry.hasMood)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: mood.color.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${mood.emoji} ${mood.label}',
                            style: const TextStyle(
                              color: AppColors.ivory,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (entry.review.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      entry.review,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.slate,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
