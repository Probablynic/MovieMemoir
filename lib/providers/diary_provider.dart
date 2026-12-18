import 'package:flutter/foundation.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/services/database_service.dart';

/// Manages personal movie diary entries, ratings, moods, and photo memories.
class DiaryProvider extends ChangeNotifier {
  DiaryProvider({required DatabaseService databaseService})
      : _db = databaseService;

  final DatabaseService _db;

  List<DiaryEntry> _entries = [];
  bool _isLoading = false;
  bool _isDisposed = false;
  String? _moodFilter;
  String _searchQuery = '';

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  List<DiaryEntry> get entries => _entries;
  bool get isLoading => _isLoading;
  String? get moodFilter => _moodFilter;
  String get searchQuery => _searchQuery;

  List<DiaryEntry> get recentEntries => _entries.take(5).toList();
  int get totalEntries => _entries.length;

  double get averageRating {
    if (_entries.isEmpty) return 0.0;
    final sum = _entries.fold<double>(0.0, (acc, e) => acc + e.rating);
    return sum / _entries.length;
  }

  List<DiaryEntry> get filteredEntries {
    return _entries.where((entry) {
      if (_moodFilter != null && entry.mood != _moodFilter) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final inTitle = entry.movieTitle.toLowerCase().contains(q);
        final inReview = entry.review.toLowerCase().contains(q);
        if (!inTitle && !inReview) return false;
      }
      return true;
    }).toList();
  }

  List<DiaryEntry> entriesForMovie(int tmdbId) {
    return _entries.where((e) => e.tmdbId == tmdbId).toList();
  }

  Future<void> loadEntries({
    bool forceRemoteSync = false,
    bool showLoading = true,
  }) async {
    if (showLoading) {
      _isLoading = true;
      _safeNotify();
    }
    try {
      if (forceRemoteSync) {
        await _db.syncNowFromFirestore();
      }
      _entries = await _db.getDiaryEntries();
    } finally {
      if (_isLoading) {
        _isLoading = false;
      }
      _safeNotify();
    }
  }

  Future<DiaryEntry> addEntry({
    required Movie movie,
    required DateTime watchDate,
    required double rating,
    required String review,
    required String mood,
    List<String> photoPaths = const [],
  }) async {
    try {
      final draft = DiaryEntry(
        movieId: movie.id ?? 0,
        tmdbId: movie.tmdbId,
        movieTitle: movie.title,
        moviePosterPath: movie.posterPath,
        movieReleaseDate: movie.releaseDate,
        watchDate: watchDate,
        rating: rating,
        review: review.trim(),
        mood: mood,
        photoPaths: photoPaths,
        createdAt: DateTime.now(),
      );

      final created = await _db.insertDiaryEntry(movie, draft);
      await loadEntries();
      return created;
    } catch (e, st) {
      debugPrint('DiaryProvider.addEntry failed: $e\n$st');
      rethrow;
    }
  }

  Future<void> updateEntry(DiaryEntry entry) async {
    try {
      await _db.updateDiaryEntry(entry);
      await loadEntries();
    } catch (e, st) {
      debugPrint('DiaryProvider.updateEntry failed: $e\n$st');
      rethrow;
    }
  }

  Future<void> deleteEntry(int id) async {
    try {
      await _db.deleteDiaryEntry(id);
      await loadEntries();
    } catch (e, st) {
      debugPrint('DiaryProvider.deleteEntry failed: $e\n$st');
      rethrow;
    }
  }

  void setMoodFilter(String? mood) {
    _moodFilter = (_moodFilter == mood) ? null : mood;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void clearLocalCache() {
    _entries = [];
    _moodFilter = null;
    _searchQuery = '';
    notifyListeners();
  }
}
