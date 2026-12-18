import 'dart:async';
import 'package:flutter/material.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/screens/movie_details_screen.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/empty_state_widget.dart';
import 'package:movie_memoir/widgets/movie_card.dart';
import 'package:movie_memoir/widgets/movie_carousel.dart';
import 'package:provider/provider.dart';

/// Movie discovery, live TMDB search, genre filtering, and release year filtering.
class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  static const List<int> _yearOptions = [
    2025,
    2024,
    2023,
    2022,
    2021,
    2020,
    2019,
    2018,
    2016,
    2014,
    2010,
    2001,
    2000,
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      context.read<MovieProvider>().searchAndFilter(query: value);
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final movieProvider = context.watch<MovieProvider>();
    final genreEntries = movieProvider.genres.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // Title & Search Bar
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Discover',
                          style: Theme.of(context).textTheme.displayMedium,
                        ),
                        if (movieProvider.hasActiveDiscoverFilter)
                          TextButton(
                            onPressed: () {
                              _searchController.clear();
                              movieProvider.clearDiscoverFilters();
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.gold,
                            ),
                            child: const Text('Reset Filters'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      onSubmitted: (value) =>
                          movieProvider.searchAndFilter(query: value),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search movies, directors, genres...',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.gold,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.slate,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  movieProvider.searchAndFilter(query: '');
                                  setState(() {});
                                },
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Genre Filter Chips
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All Genres'),
                        selected: movieProvider.selectedGenreId == null,
                        onSelected: (_) {
                          movieProvider.searchAndFilter(clearGenre: true);
                        },
                      ),
                    ),
                    ...genreEntries.map((entry) {
                      final isSelected =
                          movieProvider.selectedGenreId == entry.key;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(entry.value),
                          selected: isSelected,
                          onSelected: (_) {
                            if (isSelected) {
                              movieProvider.searchAndFilter(clearGenre: true);
                            } else {
                              movieProvider.searchAndFilter(genreId: entry.key);
                            }
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),

            // Release Year Filter Chips
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 16),
                child: SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: const Text('All Years'),
                          selected: movieProvider.selectedYear == null,
                          onSelected: (_) {
                            movieProvider.searchAndFilter(clearYear: true);
                          },
                        ),
                      ),
                      ..._yearOptions.map((year) {
                        final isSelected = movieProvider.selectedYear == year;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('$year'),
                            selected: isSelected,
                            onSelected: (_) {
                              if (isSelected) {
                                movieProvider.searchAndFilter(clearYear: true);
                              } else {
                                movieProvider.searchAndFilter(year: year);
                              }
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),

            // Filtered Grid OR Discovery Carousels + Grid
            if (movieProvider.isLoadingDiscover)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.gold),
                  ),
                ),
              )
            else if (movieProvider.hasActiveDiscoverFilter) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    movieProvider.discoverTotalResults >
                            movieProvider.discoverResults.length
                        ? 'Results (${movieProvider.discoverResults.length} of ${movieProvider.discoverTotalResults})'
                        : 'Results (${movieProvider.discoverResults.length})',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              if (movieProvider.discoverResults.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyStateWidget(
                    icon: Icons.movie_filter_outlined,
                    title: movieProvider.errorMessage != null
                        ? 'Unable to reach TMDB'
                        : 'No matching films found',
                    message: movieProvider.errorMessage ??
                        'Try adjusting your search keywords, genre, or release year filter.',
                    actionLabel: movieProvider.errorMessage != null
                        ? 'Retry'
                        : 'Clear Filters',
                    onAction: () {
                      if (movieProvider.errorMessage != null) {
                        movieProvider.searchAndFilter();
                      } else {
                        _searchController.clear();
                        movieProvider.clearDiscoverFilters();
                      }
                    },
                  ),
                )
              else ...[
                if (movieProvider.discoverResults.isEmpty &&
                  movieProvider.trendingMovies.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyStateWidget(
                    icon: Icons.cloud_off_rounded,
                    title: 'TMDB Discovery Unavailable',
                    message: movieProvider.errorMessage ??
                        'No movies loaded yet. Pull to refresh or retry.',
                    actionLabel: 'Retry',
                    onAction: () => movieProvider.refreshHome(),
                  ),
                )
              else
                _buildPosterGrid(movieProvider.discoverResults),
                if (movieProvider.canLoadMoreDiscover)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                      child: OutlinedButton(
                        onPressed: movieProvider.isLoadingMoreDiscover
                            ? null
                            : () => movieProvider.loadMoreDiscoverMovies(),
                        child: movieProvider.isLoadingMoreDiscover
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.gold,
                                ),
                              )
                            : const Text('Load More Movies'),
                      ),
                    ),
                  ),
              ],
            ] else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: MovieCarousel(
                    title: 'Trending Movies',
                    movies: movieProvider.trendingMovies,
                    onMovieTap: (m) => _openDetails(context, m),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: MovieCarousel(
                    title: 'Popular Now',
                    movies: movieProvider.popularMovies,
                    onMovieTap: (m) => _openDetails(context, m),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: MovieCarousel(
                    title: 'Upcoming Releases',
                    movies: movieProvider.upcomingMovies,
                    onMovieTap: (m) => _openDetails(context, m),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: MovieCarousel(
                    title: 'Recommended For You',
                    movies: movieProvider.recommendedMovies,
                    onMovieTap: (m) => _openDetails(context, m),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    'Browse All',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              if (movieProvider.discoverResults.isEmpty &&
                  movieProvider.trendingMovies.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyStateWidget(
                    icon: Icons.cloud_off_rounded,
                    title: 'TMDB Discovery Unavailable',
                    message: movieProvider.errorMessage ??
                        'No movies loaded yet. Pull to refresh or retry.',
                    actionLabel: 'Retry',
                    onAction: () => movieProvider.refreshHome(),
                  ),
                )
              else
                _buildPosterGrid(movieProvider.discoverResults),
              if (movieProvider.canLoadMoreDiscover)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                    child: OutlinedButton(
                      onPressed: movieProvider.isLoadingMoreDiscover
                          ? null
                          : () => movieProvider.loadMoreDiscoverMovies(),
                      child: movieProvider.isLoadingMoreDiscover
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.gold,
                              ),
                            )
                          : const Text('Load More Movies'),
                    ),
                  ),
                ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ],
        ),
      ),
    );
  }

  SliverPadding _buildPosterGrid(List<Movie> movies) {
    final movieProvider = context.read<MovieProvider>();
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 14,
          childAspectRatio: 0.56,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final movie = movies[index];
            return MovieCard(
              movie: movie,
              expandToFill: true,
              statusOverride: movieProvider.movieStatusFor(movie.tmdbId),
              personalRatingOverride:
                  movieProvider.personalRatingFor(movie.tmdbId),
              onTap: () => _openDetails(context, movie),
            );
          },
          childCount: movies.length,
        ),
      ),
    );
  }

  void _openDetails(BuildContext context, Movie movie) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MovieDetailsScreen(movie: movie),
      ),
    );
  }
}
