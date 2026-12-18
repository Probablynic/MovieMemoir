import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/providers/diary_provider.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/screens/add_diary_screen.dart';
import 'package:movie_memoir/screens/movie_details_screen.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/app_feedback.dart';
import 'package:movie_memoir/widgets/auth_dialog.dart';
import 'package:movie_memoir/widgets/empty_state_widget.dart';
import 'package:movie_memoir/widgets/mood_selector.dart';
import 'package:movie_memoir/widgets/movie_poster_image.dart';
import 'package:movie_memoir/widgets/rating_widget.dart';
import 'package:provider/provider.dart';

/// Personal movie journal showing watch dates, ratings, moods, reviews, and photos.
class MyDiaryScreen extends StatefulWidget {
  const MyDiaryScreen({super.key});

  @override
  State<MyDiaryScreen> createState() => _MyDiaryScreenState();
}

class _MyDiaryScreenState extends State<MyDiaryScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diaryProvider = context.watch<DiaryProvider>();
    final entries = diaryProvider.filteredEntries;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.obsidian,
        onPressed: () => _openAddDiary(context),
        icon: const Icon(Icons.edit_note_rounded),
        label: const Text(
          'Add Diary Entry',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Diary',
                          style: Theme.of(context).textTheme.displayMedium,
                        ),
                        Text(
                          '${diaryProvider.totalEntries} personal ${diaryProvider.totalEntries == 1 ? 'memory' : 'memories'} preserved',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () => _openAddDiary(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New Entry'),
                  ),
                ],
              ),
            ),

            if (diaryProvider.entries.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
                child: TextField(
                  controller: _searchController,
                  onChanged: diaryProvider.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Search reviews or movie titles...',
                    isDense: true,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.muted,
                    ),
                    suffixIcon: diaryProvider.searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              diaryProvider.setSearchQuery('');
                            },
                          )
                        : null,
                  ),
                ),
              ),
              MoodSelector(
                selectedMood: diaryProvider.moodFilter,
                onMoodSelected: diaryProvider.setMoodFilter,
                allowDeselect: true,
                scrollable: true,
              ),
              const SizedBox(height: 10),
            ],

            Expanded(
              child: diaryProvider.isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.gold),
                    )
                  : entries.isEmpty
                      ? EmptyStateWidget(
                          icon: Icons.auto_stories_outlined,
                          title: diaryProvider.entries.isEmpty
                              ? 'Your movie diary is empty'
                              : 'No matching diary entries',
                          message: diaryProvider.entries.isEmpty
                              ? 'Record what you watched, rate the film, tag your mood, and attach photos from the evening.'
                              : 'Try clearing your search text or mood filter.',
                          actionLabel: diaryProvider.entries.isEmpty
                              ? 'Add Diary Entry'
                              : 'Clear Filters',
                          onAction: diaryProvider.entries.isEmpty
                              ? () => _openAddDiary(context)
                              : () {
                                  _searchController.clear();
                                  diaryProvider.setSearchQuery('');
                                  if (diaryProvider.moodFilter != null) {
                                    diaryProvider.setMoodFilter(
                                      diaryProvider.moodFilter,
                                    );
                                  }
                                },
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 96),
                          itemCount: entries.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            return _DiaryEntryCard(
                              entry: entry,
                              onMovieTap: () => _openMovie(context, entry),
                              onEdit: () => _openEditDiary(context, entry),
                              onDelete: () => _confirmDelete(context, entry),
                              onPhotoTap: (path) =>
                                  _showPhotoLightbox(context, path),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAddDiary(BuildContext context) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AddDiaryScreen()),
    );
  }

  Future<void> _openEditDiary(BuildContext context, DiaryEntry entry) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddDiaryScreen(existingEntry: entry),
      ),
    );
  }

  void _openMovie(BuildContext context, DiaryEntry entry) {
    final movieProvider = context.read<MovieProvider>();
    final saved = movieProvider.findSavedMovie(entry.tmdbId);
    final movie = saved ??
        Movie(
          id: entry.movieId,
          tmdbId: entry.tmdbId,
          title: entry.movieTitle,
          posterPath: entry.moviePosterPath,
          releaseDate: entry.movieReleaseDate,
        );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MovieDetailsScreen(movie: movie),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, DiaryEntry entry) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    final confirmed = await AppFeedback.confirmDelete(
      context,
      title: 'Delete Journal Entry?',
      message:
          'Are you sure you want to delete your journal entry for "${entry.movieTitle}"? This action cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (!confirmed || entry.id == null || !context.mounted) return;
    try {
      await context.read<DiaryProvider>().deleteEntry(entry.id!);
      if (!context.mounted) return;
      await context.read<MovieProvider>().refreshLibrary();
      if (!context.mounted) return;
      AppFeedback.showSuccess(context, 'Journal entry deleted successfully!');
    } catch (e, st) {
      debugPrint('Failed to delete diary entry: $e\n$st');
      if (!context.mounted) return;
      AppFeedback.showError(
        context,
        'Unable to delete journal entry. Please try again.',
      );
    }
  }

  Future<void> _showPhotoLightbox(BuildContext context, String path) async {
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: AppColors.obsidian,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            InteractiveViewer(
              child: LocalPhotoImage(
                path: path,
                fit: BoxFit.contain,
                borderRadius: 12,
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: CircleAvatar(
                backgroundColor: const Color(0xBB0A0A0F),
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, color: AppColors.ivory),
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiaryEntryCard extends StatelessWidget {
  const _DiaryEntryCard({
    required this.entry,
    required this.onMovieTap,
    required this.onEdit,
    required this.onDelete,
    required this.onPhotoTap,
  });

  final DiaryEntry entry;
  final VoidCallback onMovieTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<String> onPhotoTap;

  @override
  Widget build(BuildContext context) {
    final mood = entry.moodInfo;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: onMovieTap,
                child: MoviePosterImage(
                  imageUrl: entry.moviePosterUrl,
                  title: entry.movieTitle,
                  width: 68,
                  height: 100,
                  borderRadius: 10,
                ),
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
                          child: GestureDetector(
                            onTap: onMovieTap,
                            child: Text(
                              entry.movieTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.ivory,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: onEdit,
                          tooltip: 'Edit entry',
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 19,
                            color: AppColors.slate,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          onPressed: onDelete,
                          tooltip: 'Delete entry',
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: AppColors.crimson,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 12,
                          color: AppColors.muted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          DateFormat('MMM d, yyyy').format(entry.watchDate),
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        RatingWidget(
                          rating: entry.rating,
                          starSize: 17,
                          showValueLabel: true,
                        ),
                        if (entry.hasMood)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: mood.color.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: mood.color.withValues(alpha: 0.6),
                              ),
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
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (entry.review.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              entry.review,
              style: const TextStyle(
                color: AppColors.ivory,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ],
          if (entry.photoPaths.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: entry.photoPaths.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final path = entry.photoPaths[idx];
                  return GestureDetector(
                    onTap: () => onPhotoTap(path),
                    child: LocalPhotoImage(
                      path: path,
                      width: 84,
                      height: 84,
                      borderRadius: 10,
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
