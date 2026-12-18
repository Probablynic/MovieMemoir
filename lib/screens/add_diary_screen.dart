import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/providers/diary_provider.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/providers/profile_provider.dart';
import 'package:movie_memoir/services/storage_service.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/app_feedback.dart';
import 'package:movie_memoir/widgets/auth_dialog.dart';
import 'package:movie_memoir/widgets/mood_selector.dart';
import 'package:movie_memoir/widgets/movie_poster_image.dart';
import 'package:movie_memoir/widgets/rating_widget.dart';
import 'package:provider/provider.dart';

/// Screen to create or edit a personal movie diary entry with rating, mood, and photos.
class AddDiaryScreen extends StatefulWidget {
  const AddDiaryScreen({
    super.key,
    this.existingEntry,
    this.preselectedMovie,
  });

  final DiaryEntry? existingEntry;
  final Movie? preselectedMovie;

  @override
  State<AddDiaryScreen> createState() => _AddDiaryScreenState();
}

class _AddDiaryScreenState extends State<AddDiaryScreen> {
  final _reviewController = TextEditingController();
  final _imagePicker = ImagePicker();
  final _storageService = StorageService();

  Movie? _selectedMovie;
  late DateTime _watchDate;
  double _rating = 4.0;
  String _selectedMood = '';
  List<String> _photoPaths = [];
  String? _movieError;
  bool _isSaving = false;
  bool _isUploadingPhotos = false;

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final entry = widget.existingEntry!;
      _selectedMovie = Movie(
        id: entry.movieId,
        tmdbId: entry.tmdbId,
        title: entry.movieTitle,
        posterPath: entry.moviePosterPath,
        releaseDate: entry.movieReleaseDate,
      );
      _watchDate = entry.watchDate;
      _rating = entry.rating;
      _selectedMood = entry.mood;
      _photoPaths = List<String>.from(entry.photoPaths);
      _reviewController.text = entry.review;
    } else {
      _selectedMovie = widget.preselectedMovie;
      _watchDate = DateTime.now();
    }
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Diary Entry' : 'New Diary Entry'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const RequiredFieldLabel('1. Movie', isRequired: true),
            const SizedBox(height: 8),
            _buildMoviePickerCard(context),
            if (_movieError != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.crimson,
                    size: 15,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _movieError!,
                    style: const TextStyle(
                      color: AppColors.crimson,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 22),

            const RequiredFieldLabel('2. Date Watched', isRequired: true),
            const SizedBox(height: 8),
            InkWell(
              onTap: _isSaving ? null : _pickWatchDate,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_rounded,
                      color: AppColors.gold,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      DateFormat('EEEE, MMM d, yyyy').format(_watchDate),
                      style: const TextStyle(
                        color: AppColors.ivory,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'Change',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            const RequiredFieldLabel('3. Your Rating', isRequired: true),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  RatingWidget(
                    rating: _rating,
                    starSize: 32,
                    onRatingChanged: _isSaving
                        ? null
                        : (value) {
                            setState(() => _rating = value);
                          },
                  ),
                  const Spacer(),
                  Text(
                    '${_rating.toStringAsFixed(1)} / 5.0',
                    style: const TextStyle(
                      color: AppColors.goldBright,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            const RequiredFieldLabel(
              '4. How Did It Make You Feel?',
              isRequired: false,
            ),
            const SizedBox(height: 10),
            MoodSelector(
              selectedMood: _selectedMood.isEmpty ? null : _selectedMood,
              allowDeselect: true,
              onMoodSelected: (mood) {
                if (_isSaving) return;
                setState(() {
                  _selectedMood = (_selectedMood == mood) ? '' : mood;
                });
              },
            ),
            const SizedBox(height: 22),

            const RequiredFieldLabel(
              '5. Personal Reflection',
              isRequired: false,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _reviewController,
              enabled: !_isSaving,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText:
                    'Write your honest thoughts, favorite scene, or who you watched it with...',
              ),
            ),
            const SizedBox(height: 22),

            Row(
              children: [
                const Expanded(
                  child: RequiredFieldLabel(
                    '6. Photo Memories',
                    isRequired: false,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: (_isSaving || _isUploadingPhotos)
                      ? null
                      : _pickPhotosFromGallery,
                  icon: _isUploadingPhotos
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.gold,
                          ),
                        )
                      : const Icon(Icons.add_photo_alternate_outlined, size: 18),
                  label: Text(
                    _isUploadingPhotos ? 'Uploading...' : 'Add from Gallery',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_photoPaths.isEmpty)
              InkWell(
                onTap: (_isSaving || _isUploadingPhotos)
                    ? null
                    : _pickPhotosFromGallery,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      if (_isUploadingPhotos)
                        const SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: AppColors.gold,
                          ),
                        )
                      else
                        const Icon(
                          Icons.photo_library_outlined,
                          color: AppColors.gold,
                          size: 28,
                        ),
                      const SizedBox(height: 8),
                      Text(
                        _isUploadingPhotos
                            ? 'Processing selected photos...'
                            : 'Attach ticket stubs, theater snacks, or moments',
                        style: const TextStyle(
                          color: AppColors.slate,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SizedBox(
                height: 104,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _photoPaths.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    return Stack(
                      children: [
                        LocalPhotoImage(
                          path: _photoPaths[index],
                          width: 104,
                          height: 104,
                          borderRadius: 12,
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: _isSaving
                                ? null
                                : () => _confirmRemovePhoto(index),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Color(0xCC0A0A0F),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: AppColors.ivory,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_isSaving || _isUploadingPhotos) ? null : _saveEntry,
                child: _isSaving
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.obsidian,
                            ),
                          ),
                          SizedBox(width: 10),
                          Text('Saving...'),
                        ],
                      )
                    : Text(
                        _isEditing ? 'Save Changes' : 'Save Diary Entry',
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoviePickerCard(BuildContext context) {
    final movie = _selectedMovie;
    final hasError = _movieError != null;
    return InkWell(
      onTap: (_isEditing || _isSaving)
          ? null
          : () => _openMoviePickerSheet(context),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hasError
                ? AppColors.crimson
                : (movie != null
                    ? AppColors.gold.withValues(alpha: 0.45)
                    : AppColors.border),
            width: hasError ? 1.5 : 1,
          ),
        ),
        child: movie == null
            ? Row(
                children: [
                  Icon(
                    Icons.movie_outlined,
                    color: hasError ? AppColors.crimson : AppColors.gold,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select a Watched Movie',
                          style: TextStyle(
                            color: AppColors.ivory,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Tap to choose from your watched list or library',
                          style: TextStyle(color: AppColors.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.slate),
                ],
              )
            : Row(
                children: [
                  MoviePosterImage(
                    imageUrl: movie.posterUrl,
                    title: movie.title,
                    width: 52,
                    height: 76,
                    borderRadius: 8,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          movie.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ivory,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          movie.releaseYear,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!_isEditing)
                    const Text(
                      'Change',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Future<void> _openMoviePickerSheet(BuildContext context) async {
    final movieProvider = context.read<MovieProvider>();
    final watched = movieProvider.watchedMovies;
    final allCandidates = watched.isNotEmpty
        ? watched
        : [
            ...movieProvider.watchlistMovies,
            ...movieProvider.trendingMovies,
          ];

    final seen = <int>{};
    final movies = allCandidates.where((m) => seen.add(m.tmdbId)).toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          builder: (_, scrollController) {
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
                  const SizedBox(height: 16),
                  Text(
                    watched.isNotEmpty
                        ? 'Your Watched Movies'
                        : 'Choose a Movie to Log',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    watched.isNotEmpty
                        ? 'Select a film from your watched library'
                        : 'Mark movies as watched in Discover or pick one below',
                    style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: movies.isEmpty
                        ? const Center(
                            child: Text(
                              'No movies available yet. Explore Discover first!',
                              style: TextStyle(color: AppColors.slate),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            itemCount: movies.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = movies[index];
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side:
                                      const BorderSide(color: AppColors.border),
                                ),
                                tileColor: AppColors.cardSurface,
                                leading: MoviePosterImage(
                                  imageUrl: item.posterUrl,
                                  title: item.title,
                                  width: 42,
                                  height: 62,
                                  borderRadius: 6,
                                ),
                                title: Text(
                                  item.title,
                                  style: const TextStyle(
                                    color: AppColors.ivory,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  item.releaseYear,
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.gold,
                                ),
                                onTap: () {
                                  setState(() {
                                    _selectedMovie = item;
                                    _movieError = null;
                                  });
                                  Navigator.of(sheetCtx).pop();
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

  Future<void> _pickWatchDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _watchDate,
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: AppTheme.darkTheme.copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.gold,
              onPrimary: AppColors.obsidian,
              surface: AppColors.charcoal,
              onSurface: AppColors.ivory,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _watchDate = picked);
    }
  }

  Future<void> _pickPhotosFromGallery() async {
    if (_isUploadingPhotos) return;
    final profileProvider = context.read<ProfileProvider>();
    setState(() => _isUploadingPhotos = true);

    try {
      final pickedFiles = await _imagePicker.pickMultiImage(
        maxWidth: 720,
        imageQuality: 65,
      );
      if (pickedFiles.isEmpty) {
        return;
      }

      final List<String> resolved = [];
      int failedCount = 0;
      final activeUid = profileProvider.uid;
      final uploadToCloud = _storageService.isAvailable &&
          profileProvider.isSignedIn &&
          activeUid != null &&
          activeUid.isNotEmpty;

      for (final file in pickedFiles) {
        try {
          final path = await AppFeedback.validateAndResolvePickedImage(file);
          if (uploadToCloud) {
            final bytes = await file.readAsBytes();
            final url = await _storageService.uploadDiaryPhoto(
              uid: activeUid,
              bytes: bytes,
              filename: file.name,
            );
            resolved.add(url);
          } else {
            resolved.add(path);
          }
        } catch (e) {
          debugPrint('Invalid diary photo ignored: $e');
          failedCount++;
        }
      }

      if (!mounted) return;
      if (resolved.isNotEmpty) {
        setState(() {
          for (final item in resolved) {
            if (!_photoPaths.contains(item)) {
              _photoPaths.add(item);
            }
          }
        });
        if (failedCount > 0) {
          AppFeedback.showError(
            context,
            'Photo upload failed. Please check the image and try again.',
          );
        } else {
          AppFeedback.showSuccess(context, 'Photo uploaded successfully!');
        }
      } else if (failedCount > 0) {
        AppFeedback.showError(
          context,
          'Photo upload failed. Please check the image and try again.',
        );
      }
    } catch (e, st) {
      debugPrint('Diary photo upload error: $e\n$st');
      if (!mounted) return;
      AppFeedback.showError(
        context,
        'Photo upload failed. Please check the image and try again.',
      );
    } finally {
      if (mounted) setState(() => _isUploadingPhotos = false);
    }
  }

  Future<void> _confirmRemovePhoto(int index) async {
    final confirmed = await AppFeedback.confirmDelete(
      context,
      title: 'Remove Photo?',
      message:
          'Are you sure you want to remove this photo memory? This action cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !mounted) return;
    setState(() => _photoPaths.removeAt(index));
    AppFeedback.showSuccess(context, 'Photo memory removed.');
  }

  Future<void> _saveEntry() async {
    if (_isSaving) return;

    if (_selectedMovie == null) {
      setState(() {
        _movieError = 'Please select a movie before saving.';
      });
      AppFeedback.showError(context, 'Please fill in all required fields.');
      return;
    }

    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !mounted) return;

    setState(() {
      _movieError = null;
      _isSaving = true;
    });

    final diaryProvider = context.read<DiaryProvider>();
    final movieProvider = context.read<MovieProvider>();

    try {
      if (_isEditing) {
        final updated = widget.existingEntry!.copyWith(
          watchDate: _watchDate,
          rating: _rating,
          review: _reviewController.text.trim(),
          mood: _selectedMood,
          photoPaths: _photoPaths,
        );
        await diaryProvider.updateEntry(updated);
      } else {
        await diaryProvider.addEntry(
          movie: _selectedMovie!,
          watchDate: _watchDate,
          rating: _rating,
          review: _reviewController.text.trim(),
          mood: _selectedMood,
          photoPaths: _photoPaths,
        );
      }
      await movieProvider.refreshLibrary();
      if (!mounted) return;
      AppFeedback.showSuccess(context, 'Journal entry saved successfully!');
      Navigator.of(context).pop(true);
    } on FirebaseException catch (e, st) {
      debugPrint('Firestore diary save failed: $e\n$st');
      if (!mounted) return;
      AppFeedback.showError(
        context,
        AuthPromptHelper.friendlyFirestoreError(e),
      );
    } catch (e, st) {
      debugPrint('Failed to save diary entry: $e\n$st');
      if (!mounted) return;
      AppFeedback.showError(context, 'Unable to save your journal entry.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
