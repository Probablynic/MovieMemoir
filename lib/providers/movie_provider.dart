import 'package:flutter/foundation.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/models/movie_collection.dart';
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
  String? _errorMessage;
  String _searchQuery = '';
  int? _selectedGenreId;
  int? _selectedYear;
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

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;
    final key = await _prefs.getTmdbApiKey();
    _api.updateApiKey(key);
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
    } catch (e) {
      _errorMessage = 'Unable to load movies right now.';
    } finally {
      _isLoadingHome = false;
      _safeNotify();
    }
  }

  Future<void> refreshLibrary() async {
    _watchlistMovies = await _db.getWatchlistMovies();
    _collections = await _db.getCollections();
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
      _discoverResults = await _api.searchMovies(
        _searchQuery,
        genreId: _selectedGenreId,
        year: _selectedYear,
      );
    } catch (_) {
      _errorMessage = 'Search failed. Please try again.';
    } finally {
      _isLoadingDiscover = false;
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
    final updated = await _db.setWatchlistStatus(movie, Movie.statusWantToWatch);
    await refreshLibrary();
    return updated;
  }

  Future<Movie> markAsWatched(Movie movie) async {
    final updated = await _db.setWatchlistStatus(movie, Movie.statusWatched);
    await refreshLibrary();
    return updated;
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
    await _db.removeFromWatchlist(tmdbId);
    await refreshLibrary();
  }

  Future<void> updatePersonalRating(Movie movie, double rating) async {
    await _db.updatePersonalRating(movie, rating);
    await refreshLibrary();
  }

  Future<MovieCollection> createCollection(
    String name,
    String description,
  ) async {
    final created = await _db.createCollection(name, description);
    await refreshLibrary();
    return created;
  }

  Future<void> updateCollection(
    int id,
    String name,
    String description,
  ) async {
    await _db.updateCollection(id, name, description);
    await refreshLibrary();
  }

  Future<void> deleteCollection(int id) async {
    await _db.deleteCollection(id);
    await refreshLibrary();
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
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      await _prefs.setTmdbApiKey('');
      _api.updateApiKey('');
      await refreshHome();
      return true;
    }
    final valid = await _api.validateApiKey(trimmed);
    if (valid) {
      await _prefs.setTmdbApiKey(trimmed);
      _api.updateApiKey(trimmed);
      await refreshHome();
      return true;
    }
    return false;
  }

  Future<void> clearAllUserData() async {
    await _db.clearAllUserData();
    await refreshLibrary();
  }
}
