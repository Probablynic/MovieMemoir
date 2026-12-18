import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/providers/diary_provider.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/screens/add_diary_screen.dart';
import 'package:movie_memoir/screens/movie_details_screen.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/app_feedback.dart';
import 'package:movie_memoir/widgets/auth_dialog.dart';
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
  final Set<int> _busyMovieIds = {};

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
                children: [
                  Expanded(
                    child: Text(
                      'My List',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.displayMedium,
                    ),
                  ),
                  const SizedBox(width: 12),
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
                          'Discover trending and classic cinema or add a movie entry manually to build your personal list.',
                      actionLabel: _tabController.index == 2
                          ? 'Add Watched Movie'
                          : 'Explore Movies',
                      onAction: _tabController.index == 2
                          ? () => _showMovieEntryDialog(context)
                          : widget.onGoToDiscover,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                      itemCount: currentList.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final movie = currentList[index];
                        final isBusy = _busyMovieIds.contains(movie.tmdbId);
                        return _MyListMovieCard(
                          movie: movie,
                          isBusy: isBusy,
                          onOpenDetails: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    MovieDetailsScreen(movie: movie),
                              ),
                            );
                          },
                          onToggleStatus: () =>
                              _handleToggleStatus(context, movie),
                          onEdit: () => _showMovieEntryDialog(
                            context,
                            existingMovie: movie,
                          ),
                          onRemove: () => _handleDeleteMovie(context, movie),
                          onWriteDiary: () async {
                            final authenticated =
                                await AuthPromptHelper.ensureAuthenticated(
                              context,
                            );
                            if (!authenticated || !context.mounted) return;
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

  Future<void> _handleToggleStatus(BuildContext context, Movie movie) async {
    if (_busyMovieIds.contains(movie.tmdbId)) return;
    final provider = context.read<MovieProvider>();
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    setState(() => _busyMovieIds.add(movie.tmdbId));
    try {
      final wasWatched = movie.isWatched;
      await provider.toggleWatchStatus(movie);
      if (!context.mounted) return;
      AppFeedback.showSuccess(
        context,
        wasWatched
            ? 'Movie added to your watchlist!'
            : 'Movie marked as watched!',
      );
    } on FirebaseException catch (e, st) {
      debugPrint('Firestore toggle watch status failed: $e\n$st');
      if (!context.mounted) return;
      AppFeedback.showError(
        context,
        AuthPromptHelper.friendlyFirestoreError(e),
      );
    } catch (e, st) {
      debugPrint('Failed to toggle watch status: $e\n$st');
      if (!context.mounted) return;
      AppFeedback.showError(context, 'Failed to update movie entry.');
    } finally {
      if (mounted) setState(() => _busyMovieIds.remove(movie.tmdbId));
    }
  }

  Future<void> _handleDeleteMovie(BuildContext context, Movie movie) async {
    if (_busyMovieIds.contains(movie.tmdbId)) return;
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    final confirmed = await AppFeedback.confirmDelete(
      context,
      title: 'Delete Movie?',
      message:
          'Are you sure you want to delete "${movie.title}" from your list? This action cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !context.mounted) return;

    setState(() => _busyMovieIds.add(movie.tmdbId));
    try {
      await context.read<MovieProvider>().removeFromWatchlist(movie.tmdbId);
      if (!context.mounted) return;
      AppFeedback.showSuccess(context, 'Movie entry deleted successfully!');
    } on FirebaseException catch (e, st) {
      debugPrint('Firestore delete movie failed: $e\n$st');
      if (!context.mounted) return;
      AppFeedback.showError(
        context,
        AuthPromptHelper.friendlyFirestoreError(e),
      );
    } catch (e, st) {
      debugPrint('Failed to delete movie: $e\n$st');
      if (!context.mounted) return;
      AppFeedback.showError(
        context,
        'Unable to delete movie. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busyMovieIds.remove(movie.tmdbId));
    }
  }

  Future<void> _showMovieEntryDialog(
    BuildContext context, {
    Movie? existingMovie,
  }) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    final isEditing = existingMovie != null;
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController(text: existingMovie?.title ?? '');
    final yearCtrl = TextEditingController(
      text: (existingMovie != null && existingMovie.releaseYear != 'TBA')
          ? existingMovie.releaseYear
          : '',
    );
    final notesCtrl =
        TextEditingController(text: existingMovie?.overview ?? '');

    String selectedStatus =
        existingMovie?.watchlistStatus ?? Movie.statusWatched;
    double? selectedRating = existingMovie?.personalRating;
    bool isSubmitting = false;

    final provider = context.read<MovieProvider>();
    final diaryProvider = context.read<DiaryProvider>();

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(
                isEditing ? 'Edit Movie Entry' : 'Add Watched Movie',
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const RequiredFieldLabel(
                        'Movie Title',
                        isRequired: true,
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: titleCtrl,
                        enabled: !isSubmitting,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          hintText: 'e.g., Past Lives',
                        ),
                        validator: (value) {
                          final trimmed = (value ?? '').trim();
                          if (trimmed.isEmpty) {
                            return 'Movie title is required.';
                          }
                          if (provider.hasDuplicateMovie(
                            trimmed,
                            releaseYear: yearCtrl.text.trim(),
                            excludeTmdbId: existingMovie?.tmdbId,
                          )) {
                            return 'This movie is already in your list.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      const RequiredFieldLabel(
                        'Release Year',
                        isRequired: false,
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: yearCtrl,
                        enabled: !isSubmitting,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: 'e.g., 2023',
                        ),
                        validator: (value) {
                          final trimmed = (value ?? '').trim();
                          if (trimmed.isEmpty) return null;
                          final year = int.tryParse(trimmed);
                          final maxYear = DateTime.now().year + 5;
                          if (trimmed.length != 4 ||
                              year == null ||
                              year < 1888 ||
                              year > maxYear) {
                            return 'Enter a valid 4-digit year (1888–$maxYear).';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      const RequiredFieldLabel(
                        'Viewing Status',
                        isRequired: true,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Watched'),
                                ),
                              ),
                              selected: selectedStatus == Movie.statusWatched,
                              onSelected: isSubmitting
                                  ? null
                                  : (_) {
                                      setDialogState(() {
                                        selectedStatus = Movie.statusWatched;
                                      });
                                    },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Want to Watch'),
                                ),
                              ),
                              selected:
                                  selectedStatus == Movie.statusWantToWatch,
                              onSelected: isSubmitting
                                  ? null
                                  : (_) {
                                      setDialogState(() {
                                        selectedStatus =
                                            Movie.statusWantToWatch;
                                      });
                                    },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Expanded(
                            child: RequiredFieldLabel(
                              'Personal Rating',
                              isRequired: false,
                            ),
                          ),
                          if (selectedRating != null) ...[
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: isSubmitting
                                  ? null
                                  : () {
                                      setDialogState(
                                        () => selectedRating = null,
                                      );
                                    },
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Clear',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: RatingWidget(
                          rating: selectedRating ?? 0,
                          starSize: 28,
                          showValueLabel: selectedRating != null,
                          onRatingChanged: isSubmitting
                              ? null
                              : (val) {
                                  setDialogState(() => selectedRating = val);
                                },
                        ),
                      ),
                      const SizedBox(height: 14),
                      const RequiredFieldLabel(
                        'Personal Notes',
                        isRequired: false,
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: notesCtrl,
                        enabled: !isSubmitting,
                        maxLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Optional synopsis or short thoughts...',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(dialogCtx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() => isSubmitting = true);
                          try {
                            if (isEditing) {
                              await provider.editMovieEntry(
                                existingMovie,
                                title: titleCtrl.text.trim(),
                                releaseYear: yearCtrl.text.trim(),
                                overview: notesCtrl.text.trim(),
                                status: selectedStatus,
                                personalRating: selectedRating,
                              );
                              await diaryProvider.loadEntries(
                                showLoading: false,
                              );
                            } else {
                              await provider.addCustomMovie(
                                title: titleCtrl.text.trim(),
                                releaseYear: yearCtrl.text.trim(),
                                overview: notesCtrl.text.trim(),
                                status: selectedStatus,
                                personalRating: selectedRating,
                              );
                            }
                            if (dialogCtx.mounted) {
                              Navigator.of(dialogCtx).pop();
                            }
                            if (context.mounted) {
                              AppFeedback.showSuccess(
                                context,
                                isEditing
                                    ? 'Movie entry updated successfully!'
                                    : 'Movie entry added successfully!',
                              );
                            }
                          } on FirebaseException catch (e, st) {
                            debugPrint('Firestore movie save error: $e\n$st');
                            if (dialogCtx.mounted) {
                              setDialogState(() => isSubmitting = false);
                            }
                            if (context.mounted) {
                              AppFeedback.showError(
                                context,
                                AuthPromptHelper.friendlyFirestoreError(e),
                              );
                            }
                          } catch (e, st) {
                            debugPrint('Save movie entry error: $e\n$st');
                            if (dialogCtx.mounted) {
                              setDialogState(() => isSubmitting = false);
                            }
                            if (context.mounted) {
                              AppFeedback.showError(
                                context,
                                isEditing
                                    ? 'Failed to update movie entry.'
                                    : 'Failed to add movie. Please try again.',
                              );
                            }
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.obsidian,
                          ),
                        )
                      : Text(isEditing ? 'Save Changes' : 'Save Movie'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showRatingDialog(BuildContext context, Movie movie) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    double tempRating = movie.personalRating ?? 4.0;
    bool isSaving = false;

    await showDialog<void>(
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
                    onRatingChanged: isSaving
                        ? null
                        : (val) {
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
                  onPressed:
                      isSaving ? null : () => Navigator.of(dialogCtx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          setDialogState(() => isSaving = true);
                          try {
                            await context
                                .read<MovieProvider>()
                                .updatePersonalRating(movie, tempRating);
                            if (dialogCtx.mounted) {
                              Navigator.of(dialogCtx).pop();
                            }
                            if (context.mounted) {
                              AppFeedback.showSuccess(
                                context,
                                'Rating saved successfully!',
                              );
                            }
                          } on FirebaseException catch (e, st) {
                            debugPrint('Firestore rating save failed: $e\n$st');
                            if (dialogCtx.mounted) {
                              setDialogState(() => isSaving = false);
                            }
                            if (context.mounted) {
                              AppFeedback.showError(
                                context,
                                AuthPromptHelper.friendlyFirestoreError(e),
                              );
                            }
                          } catch (e, st) {
                            debugPrint('Rating save failed: $e\n$st');
                            if (dialogCtx.mounted) {
                              setDialogState(() => isSaving = false);
                            }
                            if (context.mounted) {
                              AppFeedback.showError(
                                context,
                                'Something went wrong. Please try again.',
                              );
                            }
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.obsidian,
                          ),
                        )
                      : const Text('Save Rating'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showQuickAddSheet(BuildContext context) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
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
          initialChildSize: 0.7,
          maxChildSize: 0.92,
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
                    children: [
                      Expanded(
                        child: Text(
                          'Add to My List',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          widget.onGoToDiscover();
                        },
                        child: const Text('Search All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        _showMovieEntryDialog(context);
                      },
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: const Text('Add Watched Movie Manually'),
                    ),
                  ),
                  const SizedBox(height: 12),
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
                                    onPressed: () async {
                                      try {
                                        if (status == Movie.statusWantToWatch) {
                                          await provider
                                              .removeFromWatchlist(m.tmdbId);
                                          if (!context.mounted) return;
                                          AppFeedback.showSuccess(
                                            context,
                                            'Movie removed from your watchlist!',
                                          );
                                        } else {
                                          await provider.addToWatchlist(m);
                                          if (!context.mounted) return;
                                          AppFeedback.showSuccess(
                                            context,
                                            'Movie added to your watchlist!',
                                          );
                                        }
                                      } on FirebaseException catch (e, st) {
                                        debugPrint(
                                          'Firestore quick add watchlist failed: $e\n$st',
                                        );
                                        if (!context.mounted) return;
                                        AppFeedback.showError(
                                          context,
                                          AuthPromptHelper.friendlyFirestoreError(
                                            e,
                                          ),
                                        );
                                      } catch (e, st) {
                                        debugPrint(
                                          'Quick add watchlist failed: $e\n$st',
                                        );
                                        if (!context.mounted) return;
                                        AppFeedback.showError(
                                          context,
                                          'Something went wrong. Please try again.',
                                        );
                                      }
                                    },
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
                                    onPressed: () async {
                                      try {
                                        if (status == Movie.statusWatched) {
                                          await provider
                                              .removeFromWatchlist(m.tmdbId);
                                          if (!context.mounted) return;
                                          AppFeedback.showSuccess(
                                            context,
                                            'Movie removed from your watchlist!',
                                          );
                                        } else {
                                          await provider.markAsWatched(m);
                                          if (!context.mounted) return;
                                          AppFeedback.showSuccess(
                                            context,
                                            'Movie marked as watched!',
                                          );
                                        }
                                      } on FirebaseException catch (e, st) {
                                        debugPrint(
                                          'Firestore quick mark watched failed: $e\n$st',
                                        );
                                        if (!context.mounted) return;
                                        AppFeedback.showError(
                                          context,
                                          AuthPromptHelper.friendlyFirestoreError(
                                            e,
                                          ),
                                        );
                                      } catch (e, st) {
                                        debugPrint(
                                          'Quick mark watched failed: $e\n$st',
                                        );
                                        if (!context.mounted) return;
                                        AppFeedback.showError(
                                          context,
                                          'Something went wrong. Please try again.',
                                        );
                                      }
                                    },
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
    required this.isBusy,
    required this.onOpenDetails,
    required this.onToggleStatus,
    required this.onEdit,
    required this.onRemove,
    required this.onWriteDiary,
    required this.onRate,
  });

  final Movie movie;
  final bool isBusy;
  final VoidCallback onOpenDetails;
  final VoidCallback onToggleStatus;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback onWriteDiary;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final isWatched = movie.isWatched;
    return InkWell(
      onTap: isBusy ? null : onOpenDetails,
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
                      if (isBusy)
                        const Padding(
                          padding: EdgeInsets.all(8),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.gold,
                            ),
                          ),
                        )
                      else
                        PopupMenuButton<String>(
                          icon: const Icon(
                            Icons.more_vert_rounded,
                            color: AppColors.slate,
                            size: 20,
                          ),
                          onSelected: (value) {
                            if (value == 'edit') onEdit();
                            if (value == 'toggle') onToggleStatus();
                            if (value == 'rate') onRate();
                            if (value == 'diary') onWriteDiary();
                            if (value == 'remove') onRemove();
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit Movie'),
                            ),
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
                                'Delete Movie',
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
                          onTap: isBusy ? null : onRate,
                          child: RatingWidget(
                            rating: movie.personalRating!,
                            starSize: 15,
                            showValueLabel: true,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        onPressed: isBusy ? null : onToggleStatus,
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
                      TextButton.icon(
                        onPressed: isBusy ? null : onWriteDiary,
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
