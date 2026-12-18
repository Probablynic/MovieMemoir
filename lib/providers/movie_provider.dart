import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/models/movie_collection.dart';
import 'package:movie_memoir/models/tmdb_account.dart';
import 'package:movie_memoir/services/database_service.dart';
import 'package:movie_memoir/services/movie_api_service.dart';
import 'package:movie_memoir/services/preferences_service.dart';

/// Manages movie discovery, TMDB queries, local watchlist, and custom collections.
class MovieProvider extends ChangeNotifier {
  MovieProvider({
    required DatabaseService databaseService,
    required MovieApiService apiService,
    required PreferencesService preferencesService,
  })  : _db = databaseService,
        _api = apiService,
        _prefs = preferencesService;

  final DatabaseService _db;
  final MovieApiService _api;
  final PreferencesService _prefs;

  List<Movie> _trendingMovies = [];
  List<Movie> _popularMovies = [];
  List<Movie> _upcomingMovies = [];
  List<Movie> _recommendedMovies = [];
  List<Movie> _discoverResults = [];
  Map<int, String> _genres = {};
  List<Movie> _watchlistMovies = [];
  List<MovieCollection> _collections = [];

  bool _isLoadingHome = false;
  bool _isLoadingDiscover = false;
  bool _isLoadingMoreDiscover = false;
  String? _errorMessage;
  String _searchQuery = '';
  int? _selectedGenreId;
  int? _selectedYear;
  int _discoverPage = 1;
  int _discoverTotalPages = 1;
  int _discoverTotalResults = 0;
  bool _isInitialized = false;
  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  List<Movie> get trendingMovies => _trendingMovies;
  List<Movie> get popularMovies => _popularMovies;
  List<Movie> get upcomingMovies => _upcomingMovies;
  List<Movie> get recommendedMovies => _recommendedMovies;
  List<Movie> get discoverResults => _discoverResults;
  Map<int, String> get genres => _genres;
  List<Movie> get watchlistMovies => _watchlistMovies;
  List<MovieCollection> get collections => _collections;

  bool get isLoadingHome => _isLoadingHome;
  bool get isLoadingDiscover => _isLoadingDiscover;
  bool get isLoadingMoreDiscover => _isLoadingMoreDiscover;
  int get discoverTotalResults => _discoverTotalResults;
  bool get canLoadMoreDiscover =>
      _discoverPage < _discoverTotalPages && !_isLoadingDiscover;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  int? get selectedGenreId => _selectedGenreId;
  int? get selectedYear => _selectedYear;
  bool get isInitialized => _isInitialized;
  bool get hasActiveDiscoverFilter =>
      _searchQuery.trim().isNotEmpty ||
      _selectedGenreId != null ||
      _selectedYear != null;

  bool get hasApiKey => _api.hasApiKey;
  bool get isUsingDemoCatalog => _api.lastResponseUsedFallback;

  Movie? get featuredMovie =>
      _trendingMovies.isNotEmpty ? _trendingMovies.first : null;

  List<Movie> get wantToWatchMovies => _watchlistMovies
      .where((m) => m.watchlistStatus == Movie.statusWantToWatch)
      .toList();

  List<Movie> get watchedMovies => _watchlistMovies
      .where((m) => m.watchlistStatus == Movie.statusWatched)
      .toList();

  int get watchedCount => watchedMovies.length;
  int get wantToWatchCount => wantToWatchMovies.length;

  Movie? findSavedMovie(int tmdbId) {
    for (final m in _watchlistMovies) {
      if (m.tmdbId == tmdbId) return m;
    }
    return null;
  }

  String? movieStatusFor(int tmdbId) => findSavedMovie(tmdbId)?.watchlistStatus;

  double? personalRatingFor(int tmdbId) => findSavedMovie(tmdbId)?.personalRating;

  bool hasDuplicateMovie(
    String title, {
    String? releaseYear,
    int? excludeTmdbId,
  }) {
    final normalizedTitle = title.trim().toLowerCase();
    final normalizedYear = (releaseYear ?? '').trim();
    return _watchlistMovies.any((m) {
      if (excludeTmdbId != null && m.tmdbId == excludeTmdbId) return false;
      if (m.title.trim().toLowerCase() != normalizedTitle) return false;
      if (normalizedYear.isEmpty || m.releaseYear == 'TBA') return true;
      return m.releaseYear == normalizedYear;
    });
  }

  bool hasDuplicateCollection(String name, {int? excludeId}) {
    final normalized = name.trim().toLowerCase();
    return _collections.any((c) {
      if (excludeId != null && c.id == excludeId) return false;
      return c.name.trim().toLowerCase() == normalized;
    });
  }

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;
    final key = await _prefs.getTmdbApiKey();
    final fallbackKey = await _prefs.getTmdbFallbackApiKey();
    _api.updateApiKey(key, fallbackApiKey: fallbackKey);
    await Future.wait([
      refreshLibrary(),
      refreshHome(),
    ]);
  }

  Future<void> refreshHome() async {
    _isLoadingHome = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final results = await Future.wait([
        _api.fetchGenres(),
        _api.fetchTrending(),
        _api.fetchPopular(),
        _api.fetchUpcoming(),
        _api.fetchRecommended(),
      ]);
      _genres = results[0] as Map<int, String>;
      _trendingMovies = results[1] as List<Movie>;
      _popularMovies = results[2] as List<Movie>;
      _upcomingMovies = results[3] as List<Movie>;
      _recommendedMovies = results[4] as List<Movie>;
      _discoverResults = _popularMovies;
      if (_trendingMovies.isEmpty &&
          _popularMovies.isEmpty &&
          _api.lastErrorMessage != null) {
        _errorMessage = _api.lastErrorMessage;
      }
    } catch (e) {
      _errorMessage = 'Unable to load movies right now.';
    } finally {
      _isLoadingHome = false;
      _safeNotify();
    }
  }

  Future<void> refreshLibrary({bool forceRemoteSync = false}) async {
    if (forceRemoteSync) {
      await _db.syncNowFromFirestore();
    }
    _watchlistMovies = await _db.getWatchlistMovies();
    _collections = await _db.getCollections();
    _safeNotify();
  }

  void clearLocalCache() {
    _watchlistMovies = [];
    _collections = [];
    _safeNotify();
  }

  Future<void> searchAndFilter({
    String? query,
    int? genreId,
    int? year,
    bool clearGenre = false,
    bool clearYear = false,
  }) async {
    if (query != null) _searchQuery = query;
    if (clearGenre) {
      _selectedGenreId = null;
    } else if (genreId != null) {
      _selectedGenreId = genreId;
    }
    if (clearYear) {
      _selectedYear = null;
    } else if (year != null) {
      _selectedYear = year;
    }

    _isLoadingDiscover = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final paged = await _api.searchMoviesPaged(
        _searchQuery,
        genreId: _selectedGenreId,
        year: _selectedYear,
        page: 1,
      );
      _discoverResults = paged.movies;
      _discoverPage = paged.page;
      _discoverTotalPages = paged.totalPages;
      _discoverTotalResults = paged.totalResults;
      if (_discoverResults.isEmpty && _api.lastErrorMessage != null) {
        _errorMessage = _api.lastErrorMessage;
      }
    } catch (_) {
      _errorMessage = 'Search failed. Please try again.';
    } finally {
      _isLoadingDiscover = false;
      _safeNotify();
    }
  }

  Future<void> loadMoreDiscoverMovies() async {
    if (_isLoadingMoreDiscover || !canLoadMoreDiscover) return;
    _isLoadingMoreDiscover = true;
    _safeNotify();

    try {
      final nextPage = _discoverPage + 1;
      final paged = await _api.searchMoviesPaged(
        _searchQuery,
        genreId: _selectedGenreId,
        year: _selectedYear,
        page: nextPage,
      );
      final existingIds = _discoverResults.map((m) => m.tmdbId).toSet();
      final additions =
          paged.movies.where((m) => !existingIds.contains(m.tmdbId)).toList();
      _discoverResults = [..._discoverResults, ...additions];
      _discoverPage = paged.page;
      _discoverTotalPages = paged.totalPages;
      _discoverTotalResults = paged.totalResults;
    } catch (e) {
      debugPrint('Failed to load more discover movies: $e');
    } finally {
      _isLoadingMoreDiscover = false;
      _safeNotify();
    }
  }

  Future<void> clearDiscoverFilters() async {
    _searchQuery = '';
    _selectedGenreId = null;
    _selectedYear = null;
    await searchAndFilter();
  }

  Future<Movie> loadMovieDetails(Movie movie) async {
    final detailed = await _api.fetchMovieDetails(movie);
    final saved = findSavedMovie(detailed.tmdbId);
    if (saved != null) {
      return detailed.copyWith(
        id: saved.id,
        watchlistStatus: saved.watchlistStatus,
        dateAdded: saved.dateAdded,
        personalRating: saved.personalRating,
      );
    }
    return detailed;
  }

  Future<List<Movie>> fetchSimilarMovies(int tmdbId) {
    return _api.fetchSimilarMovies(tmdbId);
  }

  Future<Movie> addToWatchlist(Movie movie) async {
    try {
      final updated =
          await _db.setWatchlistStatus(movie, Movie.statusWantToWatch);
      await refreshLibrary();
      return updated;
    } catch (e, st) {
      debugPrint('MovieProvider.addToWatchlist failed: $e\n$st');
      rethrow;
    }
  }

  Future<Movie> markAsWatched(Movie movie) async {
    try {
      final updated = await _db.setWatchlistStatus(movie, Movie.statusWatched);
      await refreshLibrary();
      return updated;
    } catch (e, st) {
      debugPrint('MovieProvider.markAsWatched failed: $e\n$st');
      rethrow;
    }
  }

  Future<Movie> addCustomMovie({
    required String title,
    String releaseYear = '',
    String overview = '',
    List<String> genres = const [],
    String status = Movie.statusWatched,
    double? personalRating,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw ArgumentError('Movie title cannot be empty.');
    }
    if (hasDuplicateMovie(trimmedTitle, releaseYear: releaseYear)) {
      throw StateError('Duplicate movie entry.');
    }

    try {
      final movie = Movie(
        tmdbId: _db.generateLocalMovieTmdbId(),
        title: trimmedTitle,
        releaseDate: releaseYear.trim().isEmpty ? '' : '${releaseYear.trim()}-01-01',
        overview: overview.trim(),
        genres: genres,
        watchlistStatus: status,
        personalRating: personalRating,
      );
      await _db.updateMovieEntry(
        movie,
        status: status,
        personalRating: personalRating,
      );
      await refreshLibrary();
      return findSavedMovie(movie.tmdbId) ?? movie;
    } catch (e, st) {
      debugPrint('MovieProvider.addCustomMovie failed: $e\n$st');
      rethrow;
    }
  }

  Future<void> editMovieEntry(
    Movie original, {
    required String title,
    String releaseYear = '',
    String overview = '',
    required String status,
    double? personalRating,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw ArgumentError('Movie title cannot be empty.');
    }
    if (hasDuplicateMovie(
      trimmedTitle,
      releaseYear: releaseYear,
      excludeTmdbId: original.tmdbId,
    )) {
      throw StateError('Duplicate movie entry.');
    }

    try {
      final normalizedDate = releaseYear.trim().isEmpty
          ? ''
          : (original.releaseDate.startsWith(releaseYear.trim())
              ? original.releaseDate
              : '${releaseYear.trim()}-01-01');
      final updated = original.copyWith(
        title: trimmedTitle,
        releaseDate: normalizedDate,
        overview: overview.trim(),
        watchlistStatus: status,
        personalRating: personalRating,
        clearPersonalRating: personalRating == null,
      );
      await _db.updateMovieEntry(
        updated,
        status: status,
        personalRating: personalRating,
      );
      await refreshLibrary();
    } catch (e, st) {
      debugPrint('MovieProvider.editMovieEntry failed: $e\n$st');
      rethrow;
    }
  }

  Future<void> toggleWatchStatus(Movie movie) async {
    final current = movieStatusFor(movie.tmdbId);
    if (current == Movie.statusWatched) {
      await addToWatchlist(movie);
    } else {
      await markAsWatched(movie);
    }
  }

  Future<void> removeFromWatchlist(int tmdbId) async {
    try {
      await _db.removeFromWatchlist(tmdbId);
      await refreshLibrary();
    } catch (e, st) {
      debugPrint('MovieProvider.removeFromWatchlist failed: $e\n$st');
      rethrow;
    }
  }

  Future<void> updatePersonalRating(Movie movie, double rating) async {
    try {
      await _db.updatePersonalRating(movie, rating);
      await refreshLibrary();
    } catch (e, st) {
      debugPrint('MovieProvider.updatePersonalRating failed: $e\n$st');
      rethrow;
    }
  }

  Future<MovieCollection> createCollection(
    String name,
    String description,
  ) async {
    if (hasDuplicateCollection(name)) {
      throw StateError('Duplicate collection name.');
    }
    try {
      final created = await _db.createCollection(name, description);
      await refreshLibrary();
      return created;
    } catch (e, st) {
      debugPrint('MovieProvider.createCollection failed: $e\n$st');
      rethrow;
    }
  }

  Future<void> updateCollection(
    int id,
    String name,
    String description,
  ) async {
    if (hasDuplicateCollection(name, excludeId: id)) {
      throw StateError('Duplicate collection name.');
    }
    try {
      await _db.updateCollection(id, name, description);
      await refreshLibrary();
    } catch (e, st) {
      debugPrint('MovieProvider.updateCollection failed: $e\n$st');
      rethrow;
    }
  }

  Future<void> deleteCollection(int id) async {
    try {
      await _db.deleteCollection(id);
      await refreshLibrary();
    } catch (e, st) {
      debugPrint('MovieProvider.deleteCollection failed: $e\n$st');
      rethrow;
    }
  }

  bool isMovieInCollection(int collectionId, int tmdbId) {
    for (final col in _collections) {
      if (col.id == collectionId) {
        return col.movies.any((m) => m.tmdbId == tmdbId);
      }
    }
    return false;
  }

  Future<void> toggleMovieInCollection(int collectionId, Movie movie) async {
    if (isMovieInCollection(collectionId, movie.tmdbId)) {
      await _db.removeMovieFromCollection(collectionId, movie.tmdbId);
    } else {
      await _db.addMovieToCollection(collectionId, movie);
    }
    await refreshLibrary();
  }

  Future<bool> updateApiKey(String key) async {
    final normalized = MovieApiService.normalizeKey(key);
    if (normalized.isEmpty) {
      await _prefs.clearTmdbConnection();
      _api.updateApiKey('');
      await Future.wait([refreshHome(), searchAndFilter()]);
      return true;
    }
    final valid = await _api.validateApiKey(normalized);
    if (valid) {
      await _prefs.setTmdbApiKey(normalized);
      _api.updateApiKey(normalized);
      await Future.wait([refreshHome(), searchAndFilter()]);
      return true;
    }
    return false;
  }

  /// Connects to TMDB for global movie search and optionally authenticates a
  /// TMDB account via `/3/account` (https://developer.themoviedb.org/reference/account-details).
  Future<TmdbAccount?> connectTmdb({
    required String apiKey,
    String? username,
    String? password,
    String? sessionId,
    int? accountId,
  }) async {
    final normalizedKey = MovieApiService.normalizeKey(apiKey);
    if (normalizedKey.isEmpty) {
      throw const TmdbAuthException('TMDB API key or token is required.');
    }

    final validKey = await _api.validateApiKey(normalizedKey);
    if (!validKey) {
      throw const TmdbAuthException(
        'Invalid TMDB API key or Read Access Token. Please double-check it.',
      );
    }

    TmdbAccount? account;
    final trimmedUser = (username ?? '').trim();
    final trimmedPass = password ?? '';
    final trimmedSession = (sessionId ?? '').trim();

    if (trimmedUser.isNotEmpty || trimmedPass.isNotEmpty) {
      if (trimmedUser.isEmpty || trimmedPass.isEmpty) {
        throw const TmdbAuthException(
          'Enter both your TMDB username and password to sign in.',
        );
      }
      account = await _api.signInWithTmdbCredentials(
        username: trimmedUser,
        password: trimmedPass,
      );
    } else if (trimmedSession.isNotEmpty || accountId != null) {
      account = await _api.fetchAccountDetails(
        sessionId: trimmedSession.isEmpty ? null : trimmedSession,
        accountId: accountId,
      );
    }

    await _prefs.setTmdbApiKey(normalizedKey);
    await _prefs.setTmdbAccount(account);
    await Future.wait([refreshHome(), searchAndFilter()]);
    return account;
  }

  Future<TmdbAccount?> refreshTmdbAccount() async {
    final savedAccount = await _prefs.getTmdbAccount();
    final sessionId = savedAccount?.sessionId ?? await _prefs.getTmdbSessionId();
    if (!_api.hasApiKey) {
      throw const TmdbAuthException('Connect a TMDB API key first.');
    }
    final refreshed = await _api.fetchAccountDetails(
      sessionId: sessionId,
      accountId: savedAccount?.id,
    );
    await _prefs.setTmdbAccount(refreshed);
    return refreshed;
  }

  Future<void> disconnectTmdb() async {
    await _prefs.clearTmdbConnection();
    _api.updateApiKey('');
    await Future.wait([refreshHome(), searchAndFilter()]);
  }

  Future<void> clearAllUserData() async {
    await _db.clearAllUserData();
    await refreshLibrary();
  }

  Future<String> exportBackupJson({
    required String username,
    required String bio,
    String? avatarPath,
  }) async {
    final dbMap = await _db.exportBackupMap();
    final payload = {
      ...dbMap,
      'profile': {
        'username': username,
        'bio': bio,
        'avatar_path': avatarPath,
      },
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<void> saveBackupSnapshot({
    required String username,
    required String bio,
    String? avatarPath,
  }) async {
    final jsonString = await exportBackupJson(
      username: username,
      bio: bio,
      avatarPath: avatarPath,
    );
    await _prefs.saveBackupSnapshot(jsonString);
  }

  Future<Map<String, dynamic>?> getBackupSnapshotSummary() async {
    final raw = await _prefs.getBackupSnapshot();
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return {
        'raw': raw,
        'exported_at': decoded['exported_at']?.toString(),
        'watchlist_count':
            decoded['watchlist'] is List ? (decoded['watchlist'] as List).length : 0,
        'diary_count': decoded['diary_entries'] is List
            ? (decoded['diary_entries'] as List).length
            : 0,
        'collections_count': decoded['collections'] is List
            ? (decoded['collections'] as List).length
            : 0,
      };
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> restoreFromBackupJson(String rawJson) async {
    final decoded = jsonDecode(rawJson.trim());
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup must be a JSON object.');
    }
    await _db.restoreBackupMap(decoded);
    await refreshLibrary();
    final profile = decoded['profile'];
    return profile is Map ? Map<String, dynamic>.from(profile) : null;
  }
}
