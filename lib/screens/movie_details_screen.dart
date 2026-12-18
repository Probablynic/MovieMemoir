import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/providers/diary_provider.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/screens/add_diary_screen.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/app_feedback.dart';
import 'package:movie_memoir/widgets/auth_dialog.dart';
import 'package:movie_memoir/widgets/movie_carousel.dart';
import 'package:movie_memoir/widgets/movie_poster_image.dart';
import 'package:movie_memoir/widgets/rating_widget.dart';
import 'package:provider/provider.dart';

/// Displays full cinematic metadata, credits, watchlist actions, and personal diary entries.
class MovieDetailsScreen extends StatefulWidget {
  const MovieDetailsScreen({super.key, required this.movie});

  final Movie movie;

  @override
  State<MovieDetailsScreen> createState() => _MovieDetailsScreenState();
}

class _MovieDetailsScreenState extends State<MovieDetailsScreen> {
  late Movie _movie;
  List<Movie> _similarMovies = [];
  bool _isLoadingDetails = true;
  bool _isUpdatingStatus = false;

  @override
  void initState() {
    super.initState();
    _movie = widget.movie;
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    final movieProvider = context.read<MovieProvider>();
    try {
      final results = await Future.wait([
        movieProvider.loadMovieDetails(_movie),
        movieProvider.fetchSimilarMovies(_movie.tmdbId),
      ]);
      if (!mounted) return;
      setState(() {
        _movie = results[0] as Movie;
        _similarMovies = results[1] as List<Movie>;
        _isLoadingDetails = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingDetails = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final movieProvider = context.watch<MovieProvider>();
    final diaryProvider = context.watch<DiaryProvider>();

    final currentStatus = movieProvider.movieStatusFor(_movie.tmdbId);
    final isWantToWatch = currentStatus == Movie.statusWantToWatch;
    final isWatched = currentStatus == Movie.statusWatched;
    final personalRating = movieProvider.personalRatingFor(_movie.tmdbId);
    final movieDiaryEntries = diaryProvider.entriesForMovie(_movie.tmdbId);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 270,
            pinned: true,
            backgroundColor: AppColors.obsidian,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: CircleAvatar(
                backgroundColor: const Color(0xAA0A0A0F),
                child: IconButton(
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.ivory,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: CircleAvatar(
                  backgroundColor: const Color(0xAA0A0A0F),
                  child: IconButton(
                    tooltip: 'Add to Collection',
                    icon: const Icon(
                      Icons.playlist_add_rounded,
                      color: AppColors.gold,
                    ),
                    onPressed: () => _showCollectionSheet(context),
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  MoviePosterImage(
                    imageUrl: _movie.backdropUrl ?? _movie.posterUrl,
                    title: _movie.title,
                    borderRadius: 0,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x550A0A0F),
                          Color(0x880A0A0F),
                          AppColors.obsidian,
                        ],
                        stops: [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Poster + Title Header
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x77000000),
                              blurRadius: 16,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                        child: MoviePosterImage(
                          imageUrl: _movie.posterUrl,
                          title: _movie.title,
                          width: 112,
                          height: 166,
                          borderRadius: 13,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _movie.title,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _MetaChip(
                                  icon: Icons.calendar_today_rounded,
                                  label: _movie.releaseYear,
                                ),
                                if (_movie.formattedRuntime.isNotEmpty)
                                  _MetaChip(
                                    icon: Icons.schedule_rounded,
                                    label: _movie.formattedRuntime,
                                  ),
                                if (_movie.voteAverage > 0)
                                  _MetaChip(
                                    icon: Icons.star_rounded,
                                    label:
                                        'TMDB ${_movie.voteAverage.toStringAsFixed(1)}',
                                    highlight: true,
                                  ),
                              ],
                            ),
                            if (personalRating != null) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  RatingWidget(
                                    rating: personalRating,
                                    starSize: 16,
                                    showValueLabel: true,
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Your rating',
                                    style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_movie.genres.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _movie.genres
                          .map(
                            (g) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.cardSurface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                g,
                                style: const TextStyle(
                                  color: AppColors.slate,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 20),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isUpdatingStatus
                              ? null
                              : () => _handleWatchlistToggle(
                                    movieProvider,
                                    isWantToWatch,
                                  ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: isWantToWatch
                                ? AppColors.goldGlow
                                : AppColors.cardSurface,
                            side: BorderSide(
                              color: isWantToWatch
                                  ? AppColors.gold
                                  : AppColors.border,
                            ),
                            foregroundColor: isWantToWatch
                                ? AppColors.goldBright
                                : AppColors.ivory,
                          ),
                          icon: Icon(
                            isWantToWatch
                                ? Icons.bookmark_added_rounded
                                : Icons.bookmark_add_outlined,
                            size: 18,
                          ),
                          label: Text(
                            isWantToWatch ? 'In Watchlist' : 'Add to Watchlist',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isUpdatingStatus
                              ? null
                              : () => _handleWatchedToggle(
                                    movieProvider,
                                    isWatched,
                                  ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: isWatched
                                ? AppColors.emerald.withValues(alpha: 0.16)
                                : AppColors.cardSurface,
                            side: BorderSide(
                              color: isWatched
                                  ? AppColors.emerald
                                  : AppColors.border,
                            ),
                            foregroundColor: isWatched
                                ? AppColors.emerald
                                : AppColors.ivory,
                          ),
                          icon: Icon(
                            isWatched
                                ? Icons.check_circle_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                          label: Text(
                            isWatched ? 'Watched' : 'Mark as Watched',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final authenticated =
                            await AuthPromptHelper.ensureAuthenticated(context);
                        if (!authenticated || !context.mounted) return;
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                AddDiaryScreen(preselectedMovie: _movie),
                          ),
                        );
                        if (mounted) {
                          await movieProvider.refreshLibrary();
                        }
                      },
                      icon: const Icon(Icons.edit_note_rounded, size: 20),
                      label: const Text('Write a Diary Entry'),
                    ),
                  ),

                  const SizedBox(height: 24),
                  Text(
                    'Synopsis',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _movie.overview.isNotEmpty
                        ? _movie.overview
                        : 'No synopsis available for this title.',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: AppColors.slate,
                        ),
                  ),

                  if (_isLoadingDetails) ...[
                    const SizedBox(height: 20),
                    const LinearProgressIndicator(
                      color: AppColors.gold,
                      backgroundColor: AppColors.cardSurface,
                    ),
                  ],

                  if (_movie.director != null && _movie.director!.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text(
                      'Director',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.movie_filter_rounded,
                            color: AppColors.gold,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _movie.director!,
                            style: const TextStyle(
                              color: AppColors.ivory,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (_movie.cast.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text(
                      'Featured Cast',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _movie.cast.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          return Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: AppColors.cardSurface,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              _movie.cast[index],
                              style: const TextStyle(
                                color: AppColors.ivory,
                                fontSize: 12.5,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],

                  // Personal Diary Section for this movie
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Your Diary Memories',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (movieDiaryEntries.isNotEmpty)
                        Text(
                          '${movieDiaryEntries.length} ${movieDiaryEntries.length == 1 ? 'entry' : 'entries'}',
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (movieDiaryEntries.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Text(
                        'No diary entries for this film yet. Tap "Write a Diary Entry" above to capture your thoughts, mood, and photos.',
                        style: TextStyle(color: AppColors.slate, fontSize: 13),
                      ),
                    )
                  else
                    ...movieDiaryEntries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _MovieDiaryMemoryCard(
                          entry: entry,
                          onEdit: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AddDiaryScreen(existingEntry: entry),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_similarMovies.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 36),
                child: MovieCarousel(
                  title: 'More Like This',
                  movies: _similarMovies,
                  onMovieTap: (selected) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => MovieDetailsScreen(movie: selected),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _handleWatchlistToggle(
    MovieProvider movieProvider,
    bool isWantToWatch,
  ) async {
    if (_isUpdatingStatus) return;
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !mounted) return;
    setState(() => _isUpdatingStatus = true);
    try {
      if (isWantToWatch) {
        await movieProvider.removeFromWatchlist(_movie.tmdbId);
        if (!mounted) return;
        AppFeedback.showSuccess(
          context,
          'Movie removed from your watchlist!',
        );
      } else {
        await movieProvider.addToWatchlist(_movie);
        if (!mounted) return;
        AppFeedback.showSuccess(context, 'Movie added to your watchlist!');
      }
    } on FirebaseException catch (e, st) {
      debugPrint('Firestore watchlist update error: $e\n$st');
      if (!mounted) return;
      AppFeedback.showError(
        context,
        AuthPromptHelper.friendlyFirestoreError(e),
      );
    } catch (e, st) {
      debugPrint('Watchlist update error: $e\n$st');
      if (!mounted) return;
      AppFeedback.showError(
        context,
        'Something went wrong. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  Future<void> _handleWatchedToggle(
    MovieProvider movieProvider,
    bool isWatched,
  ) async {
    if (_isUpdatingStatus) return;
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !mounted) return;
    setState(() => _isUpdatingStatus = true);
    try {
      if (isWatched) {
        await movieProvider.removeFromWatchlist(_movie.tmdbId);
        if (!mounted) return;
        AppFeedback.showSuccess(
          context,
          'Movie removed from your watchlist!',
        );
      } else {
        await movieProvider.markAsWatched(_movie);
        if (!mounted) return;
        AppFeedback.showSuccess(context, 'Movie marked as watched!');
      }
    } on FirebaseException catch (e, st) {
      debugPrint('Firestore watched status update error: $e\n$st');
      if (!mounted) return;
      AppFeedback.showError(
        context,
        AuthPromptHelper.friendlyFirestoreError(e),
      );
    } catch (e, st) {
      debugPrint('Watched status update error: $e\n$st');
      if (!mounted) return;
      AppFeedback.showError(
        context,
        'Something went wrong. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  Future<void> _showCollectionSheet(BuildContext context) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    final movieProvider = context.read<MovieProvider>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Consumer<MovieProvider>(
          builder: (context, provider, _) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Save to Collection',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      TextButton.icon(
                        onPressed: () => _showQuickCreateCollection(context),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (provider.collections.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'You have no custom collections yet. Tap "New" to create one like "Comfort Movies".',
                        style: TextStyle(color: AppColors.slate),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: provider.collections.length,
                        itemBuilder: (context, index) {
                          final col = provider.collections[index];
                          final inCollection = provider.isMovieInCollection(
                            col.id!,
                            _movie.tmdbId,
                          );
                          return CheckboxListTile(
                            value: inCollection,
                            activeColor: AppColors.gold,
                            checkColor: AppColors.obsidian,
                            title: Text(
                              col.name,
                              style: const TextStyle(
                                color: AppColors.ivory,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${col.movies.length} ${col.movies.length == 1 ? 'film' : 'films'}',
                              style: const TextStyle(color: AppColors.muted),
                            ),
                            onChanged: (_) async {
                              try {
                                await movieProvider.toggleMovieInCollection(
                                  col.id!,
                                  _movie,
                                );
                              } on FirebaseException catch (e, st) {
                                debugPrint(
                                  'Firestore collection toggle failed: $e\n$st',
                                );
                                if (!context.mounted) return;
                                AppFeedback.showError(
                                  context,
                                  AuthPromptHelper.friendlyFirestoreError(e),
                                );
                              } catch (e, st) {
                                debugPrint('Collection toggle failed: $e\n$st');
                                if (!context.mounted) return;
                                AppFeedback.showError(
                                  context,
                                  'Something went wrong. Please try again.',
                                );
                              }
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

  Future<void> _showQuickCreateCollection(BuildContext context) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final descController = TextEditingController();
    final provider = this.context.read<MovieProvider>();
    bool isSubmitting = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('New Collection'),
            content: Form(
              key: formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const RequiredFieldLabel('Collection Name', isRequired: true),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: nameController,
                    enabled: !isSubmitting,
                    decoration: const InputDecoration(
                      hintText: 'e.g., Comfort Movies',
                    ),
                    validator: (value) {
                      final trimmed = (value ?? '').trim();
                      if (trimmed.isEmpty) {
                        return 'Collection name is required.';
                      }
                      if (provider.hasDuplicateCollection(trimmed)) {
                        return 'A collection with this name already exists.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  const RequiredFieldLabel('Description', isRequired: false),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: descController,
                    enabled: !isSubmitting,
                    decoration: const InputDecoration(
                      hintText: 'Why these films belong together',
                    ),
                  ),
                ],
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
                          final col = await provider.createCollection(
                            nameController.text.trim(),
                            descController.text.trim(),
                          );
                          if (col.id != null) {
                            await provider.toggleMovieInCollection(
                              col.id!,
                              _movie,
                            );
                          }
                          if (dialogCtx.mounted) {
                            Navigator.of(dialogCtx).pop();
                          }
                          if (mounted) {
                            AppFeedback.showSuccess(
                              this.context,
                              'Collection created successfully!',
                            );
                          }
                        } on FirebaseException catch (e, st) {
                          debugPrint('Firestore create collection error: $e\n$st');
                          if (dialogCtx.mounted) {
                            setDialogState(() => isSubmitting = false);
                          }
                          if (mounted) {
                            AppFeedback.showError(
                              this.context,
                              AuthPromptHelper.friendlyFirestoreError(e),
                            );
                          }
                        } catch (e, st) {
                          debugPrint('Create collection error: $e\n$st');
                          if (dialogCtx.mounted) {
                            setDialogState(() => isSubmitting = false);
                          }
                          if (mounted) {
                            AppFeedback.showError(
                              this.context,
                              'Something went wrong. Please try again.',
                            );
                          }
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.obsidian,
                        ),
                      )
                    : const Text('Create'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: highlight ? AppColors.goldGlow : AppColors.cardSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlight ? AppColors.gold : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: highlight ? AppColors.gold : AppColors.slate,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: highlight ? AppColors.goldBright : AppColors.slate,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _MovieDiaryMemoryCard extends StatelessWidget {
  const _MovieDiaryMemoryCard({
    required this.entry,
    required this.onEdit,
  });

  final DiaryEntry entry;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final mood = entry.moodInfo;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RatingWidget(rating: entry.rating, starSize: 16),
              if (entry.hasMood) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: mood.color.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${mood.emoji} ${mood.label}',
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Text(
                DateFormat('MMM d, yyyy').format(entry.watchDate),
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              IconButton(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                color: AppColors.slate,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (entry.review.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              entry.review,
              style: const TextStyle(
                color: AppColors.ivory,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
          ],
          if (entry.photoPaths.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: entry.photoPaths.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) => LocalPhotoImage(
                  path: entry.photoPaths[index],
                  width: 76,
                  height: 76,
                  borderRadius: 10,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
