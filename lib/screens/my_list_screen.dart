import 'package:flutter/material.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/screens/add_diary_screen.dart';
import 'package:movie_memoir/screens/movie_details_screen.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/empty_state_widget.dart';
import 'package:movie_memoir/widgets/movie_poster_image.dart';
import 'package:movie_memoir/widgets/rating_widget.dart';
import 'package:provider/provider.dart';

/// Personal movie library managing All, Want to Watch, and Watched titles.
class MyListScreen extends StatefulWidget {
  const MyListScreen({
    super.key,
    required this.onGoToDiscover,
  });

  final VoidCallback onGoToDiscover;

  @override
  State<MyListScreen> createState() => _MyListScreenState();
}

class _MyListScreenState extends State<MyListScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _filterController = TextEditingController();
  String _filterText = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _filterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final movieProvider = context.watch<MovieProvider>();
    final allMovies = movieProvider.watchlistMovies;
    final wantMovies = movieProvider.wantToWatchMovies;
    final watchedMovies = movieProvider.watchedMovies;

    List<Movie> currentList;
    if (_tabController.index == 1) {
      currentList = wantMovies;
    } else if (_tabController.index == 2) {
      currentList = watchedMovies;
    } else {
      currentList = allMovies;
    }

    if (_filterText.trim().isNotEmpty) {
      final q = _filterText.trim().toLowerCase();
      currentList = currentList
          .where((m) => m.title.toLowerCase().contains(q))
          .toList();
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'My List',
                    style: Theme.of(context).textTheme.displayMedium,
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _showQuickAddSheet(context),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Movie'),
                  ),
                ],
              ),
            ),

            // Tabs: All / Want to Watch / Watched
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  indicator: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  labelColor: AppColors.obsidian,
                  unselectedLabelColor: AppColors.slate,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  tabs: [
                    Tab(text: 'All (${allMovies.length})'),
                    Tab(text: 'Want to Watch (${wantMovies.length})'),
                    Tab(text: 'Watched (${watchedMovies.length})'),
                  ],
                ),
              ),
            ),

            if (allMovies.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: TextField(
                  controller: _filterController,
                  onChanged: (v) => setState(() => _filterText = v),
                  decoration: InputDecoration(
                    hintText: 'Filter your library...',
                    isDense: true,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.muted,
                    ),
                    suffixIcon: _filterText.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _filterController.clear();
                              setState(() => _filterText = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),

            const SizedBox(height: 8),
            Expanded(
              child: currentList.isEmpty
                  ? EmptyStateWidget(
                      icon: Icons.bookmarks_outlined,
                      title: _tabController.index == 2
                          ? 'No watched movies yet'
                          : _tabController.index == 1
                              ? 'Your watchlist is empty'
                              : 'No saved movies yet',
                      message:
                          'Discover trending and classic cinema to build your personal watchlist and watched history.',
                      actionLabel: 'Explore Movies',
                      onAction: widget.onGoToDiscover,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                      itemCount: currentList.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final movie = currentList[index];
                        return _MyListMovieCard(
                          movie: movie,
                          onOpenDetails: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    MovieDetailsScreen(movie: movie),
                              ),
                            );
                          },
                          onToggleStatus: () async {
                            await movieProvider.toggleWatchStatus(movie);
                          },
                          onRemove: () async {
                            await movieProvider
                                .removeFromWatchlist(movie.tmdbId);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Removed "${movie.title}" from My List',
                                  ),
                                ),
                              );
                          },
                          onWriteDiary: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AddDiaryScreen(preselectedMovie: movie),
                              ),
                            );
                          },
                          onRate: () => _showRatingDialog(context, movie),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRatingDialog(BuildContext context, Movie movie) async {
    double tempRating = movie.personalRating ?? 4.0;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(
                'Rate ${movie.title}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RatingWidget(
                    rating: tempRating,
                    starSize: 34,
                    onRatingChanged: (val) {
                      setDialogState(() => tempRating = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${tempRating.toStringAsFixed(1)} / 5.0 stars',
                    style: const TextStyle(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(true),
                  child: const Text('Save Rating'),
                ),
              ],
            );
          },
        );
      },
    );
    if (saved == true && context.mounted) {
      await context
          .read<MovieProvider>()
          .updatePersonalRating(movie, tempRating);
    }
  }

  Future<void> _showQuickAddSheet(BuildContext context) async {
    final movieProvider = context.read<MovieProvider>();
    final candidates = [
      ...movieProvider.trendingMovies,
      ...movieProvider.popularMovies,
    ];
    final seen = <int>{};
    final unique = candidates.where((m) => seen.add(m.tmdbId)).toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          builder: (_, controller) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Quick Add to List',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          widget.onGoToDiscover();
                        },
                        child: const Text('Search All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: Consumer<MovieProvider>(
                      builder: (_, provider, __) {
                        return ListView.separated(
                          controller: controller,
                          itemCount: unique.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, index) {
                            final m = unique[index];
                            final status = provider.movieStatusFor(m.tmdbId);
                            return Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.cardSurface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  MoviePosterImage(
                                    imageUrl: m.posterUrl,
                                    title: m.title,
                                    width: 44,
                                    height: 64,
                                    borderRadius: 6,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          m.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.ivory,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          m.releaseYear,
                                          style: const TextStyle(
                                            color: AppColors.muted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Want to Watch',
                                    onPressed: () =>
                                        provider.addToWatchlist(m),
                                    icon: Icon(
                                      status == Movie.statusWantToWatch
                                          ? Icons.bookmark_added_rounded
                                          : Icons.bookmark_add_outlined,
                                      color: status == Movie.statusWantToWatch
                                          ? AppColors.gold
                                          : AppColors.slate,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Mark Watched',
                                    onPressed: () => provider.markAsWatched(m),
                                    icon: Icon(
                                      status == Movie.statusWatched
                                          ? Icons.check_circle_rounded
                                          : Icons.check_circle_outline_rounded,
                                      color: status == Movie.statusWatched
                                          ? AppColors.emerald
                                          : AppColors.slate,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _MyListMovieCard extends StatelessWidget {
  const _MyListMovieCard({
    required this.movie,
    required this.onOpenDetails,
    required this.onToggleStatus,
    required this.onRemove,
    required this.onWriteDiary,
    required this.onRate,
  });

  final Movie movie;
  final VoidCallback onOpenDetails;
  final VoidCallback onToggleStatus;
  final VoidCallback onRemove;
  final VoidCallback onWriteDiary;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final isWatched = movie.isWatched;
    return InkWell(
      onTap: onOpenDetails,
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
              imageUrl: movie.posterUrl,
              title: movie.title,
              width: 78,
              height: 116,
              borderRadius: 10,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          movie.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ivory,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          color: AppColors.slate,
                          size: 20,
                        ),
                        onSelected: (value) {
                          if (value == 'toggle') onToggleStatus();
                          if (value == 'rate') onRate();
                          if (value == 'diary') onWriteDiary();
                          if (value == 'remove') onRemove();
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'toggle',
                            child: Text(
                              isWatched
                                  ? 'Move to Want to Watch'
                                  : 'Mark as Watched',
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'rate',
                            child: Text('Set Personal Rating'),
                          ),
                          const PopupMenuItem(
                            value: 'diary',
                            child: Text('Write Diary Entry'),
                          ),
                          const PopupMenuItem(
                            value: 'remove',
                            child: Text(
                              'Remove from List',
                              style: TextStyle(color: AppColors.crimson),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Text(
                    [
                      movie.releaseYear,
                      ...movie.genres.take(2),
                    ].join(' · '),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isWatched
                              ? AppColors.emerald.withValues(alpha: 0.16)
                              : AppColors.goldGlow,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color:
                                isWatched ? AppColors.emerald : AppColors.gold,
                          ),
                        ),
                        child: Text(
                          isWatched ? 'Watched' : 'Want to Watch',
                          style: TextStyle(
                            color: isWatched
                                ? AppColors.emerald
                                : AppColors.goldBright,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (movie.personalRating != null)
                        GestureDetector(
                          onTap: onRate,
                          child: RatingWidget(
                            rating: movie.personalRating!,
                            starSize: 15,
                            showValueLabel: true,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: onToggleStatus,
                        style: TextButton.styleFrom(
                          foregroundColor: isWatched
                              ? AppColors.slate
                              : AppColors.emerald,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: Icon(
                          isWatched
                              ? Icons.bookmark_outline_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 16,
                        ),
                        label: Text(
                          isWatched ? 'Move to Queue' : 'Mark Watched',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: onWriteDiary,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.gold,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.edit_note_rounded, size: 17),
                        label: const Text(
                          'Log Diary',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
