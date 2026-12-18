import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/models/tmdb_account.dart';

/// User-friendly exception for TMDB authentication and account errors.
class TmdbAuthException implements Exception {
  const TmdbAuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Paginated movie response from TMDB search or discover endpoints.
class PagedMoviesResult {
  const PagedMoviesResult({
    required this.movies,
    required this.page,
    required this.totalPages,
    required this.totalResults,
  });

  final List<Movie> movies;
  final int page;
  final int totalPages;
  final int totalResults;
}

/// Handles movie discovery, global search, account details, and movie detail
/// retrieval via TMDB API v3/v4 using environment-supplied credentials.
class MovieApiService {
  MovieApiService({
    http.Client? client,
    String apiKey = '',
    String fallbackApiKey = '',
  })  : _client = client ?? http.Client(),
        _apiKey = normalizeKey(apiKey),
        _fallbackApiKey = normalizeKey(fallbackApiKey);

  static const String _baseUrl = 'https://api.themoviedb.org/3';

  final http.Client _client;
  String _apiKey;
  String _fallbackApiKey;
  bool _preferFallbackApiKey = false;
  Map<int, String>? _cachedGenres;
  final Map<int, Movie> _detailsCache = {};
  final Map<int, List<Movie>> _similarCache = {};
  String? lastErrorMessage;
  bool lastResponseUsedFallback = false;

  static const Map<int, String> defaultGenreMap = {
    28: 'Action',
    12: 'Adventure',
    16: 'Animation',
    35: 'Comedy',
    80: 'Crime',
    99: 'Documentary',
    18: 'Drama',
    10751: 'Family',
    14: 'Fantasy',
    36: 'History',
    27: 'Horror',
    10402: 'Music',
    9648: 'Mystery',
    10749: 'Romance',
    878: 'Sci-Fi',
    53: 'Thriller',
    10752: 'War',
    37: 'Western',
  };

  static String normalizeKey(String key) {
    var trimmed = key.trim();
    if (trimmed.toLowerCase().startsWith('bearer ')) {
      trimmed = trimmed.substring(7).trim();
    }
    return trimmed;
  }

  void updateApiKey(String key, {String fallbackApiKey = ''}) {
    final normalized = normalizeKey(key);
    final normalizedFallback = normalizeKey(fallbackApiKey);
    if (_apiKey != normalized || _fallbackApiKey != normalizedFallback) {
      _cachedGenres = null;
      _detailsCache.clear();
      _similarCache.clear();
      lastErrorMessage = null;
      _preferFallbackApiKey = false;
    }
    _apiKey = normalized;
    _fallbackApiKey = normalizedFallback;
  }

  bool get hasApiKey => _apiKey.isNotEmpty || _fallbackApiKey.isNotEmpty;

  String get _activeCredential {
    if (_preferFallbackApiKey && _fallbackApiKey.isNotEmpty) {
      return _fallbackApiKey;
    }
    if (_apiKey.isNotEmpty) return _apiKey;
    return _fallbackApiKey;
  }

  Map<String, String> _authHeaders({
    bool includeContentType = false,
    String? credentialOverride,
  }) {
    final cred = credentialOverride ?? _activeCredential;
    final isBearer = cred.startsWith('eyJ');
    return {
      'Accept': 'application/json',
      if (includeContentType) 'Content-Type': 'application/json',
      if (isBearer) 'Authorization': 'Bearer $cred',
    };
  }

  Uri _buildUri(
    String path, {
    Map<String, String>? queryParameters,
    String? credentialOverride,
  }) {
    final cred = credentialOverride ?? _activeCredential;
    final isBearer = cred.startsWith('eyJ');
    final params = <String, String>{
      'language': 'en-US',
      ...?queryParameters,
      if (!isBearer && cred.isNotEmpty) 'api_key': cred,
    };
    return Uri.parse('$_baseUrl$path').replace(queryParameters: params);
  }

  Future<Map<String, dynamic>?> _getJson(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    final cred = _activeCredential;
    if (cred.isEmpty) {
      lastResponseUsedFallback = true;
      lastErrorMessage =
          'TMDB API credential not configured. Run with --dart-define-from-file=tmdb.env.json.';
      return null;
    }

    var uri = _buildUri(
      path,
      queryParameters: queryParameters,
      credentialOverride: cred,
    );
    var headers = _authHeaders(credentialOverride: cred);

    try {
      var response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 401 &&
          cred.startsWith('eyJ') &&
          _fallbackApiKey.isNotEmpty &&
          _fallbackApiKey != cred) {
        uri = _buildUri(
          path,
          queryParameters: queryParameters,
          credentialOverride: _fallbackApiKey,
        );
        headers = _authHeaders(credentialOverride: _fallbackApiKey);
        response = await _client
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 12));
        if (response.statusCode == 200) {
          _preferFallbackApiKey = true;
        }
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          lastResponseUsedFallback = false;
          lastErrorMessage = null;
          return decoded;
        }
        lastErrorMessage = 'Unexpected response format from TMDB.';
        return null;
      }

      if (response.statusCode == 401 || response.statusCode == 403) {
        lastErrorMessage =
            'TMDB authentication failed. Verify your Read Access Token or API key.';
      } else if (response.statusCode == 404) {
        lastErrorMessage = 'Requested movie data was not found on TMDB.';
      } else if (response.statusCode == 429) {
        lastErrorMessage =
            'TMDB rate limit reached. Please wait a moment and try again.';
      } else if (response.statusCode >= 500) {
        lastErrorMessage = 'TMDB service is temporarily unavailable.';
      } else {
        lastErrorMessage =
            'Unable to fetch movies from TMDB (HTTP ${response.statusCode}).';
      }
      debugPrint('TMDB GET $path returned HTTP ${response.statusCode}');
    } catch (e) {
      debugPrint('TMDB GET $path failed: $e');
      lastErrorMessage =
          'Unable to reach TMDB. Check your internet connection and try again.';
    }
    lastResponseUsedFallback = true;
    return null;
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> body, {
    Map<String, String>? queryParameters,
  }) async {
    final cred = _activeCredential;
    if (cred.isEmpty) {
      throw const TmdbAuthException('TMDB API key is required.');
    }

    var uri = _buildUri(
      path,
      queryParameters: queryParameters,
      credentialOverride: cred,
    );
    var headers = _authHeaders(
      includeContentType: true,
      credentialOverride: cred,
    );

    try {
      var response = await _client
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 401 &&
          cred.startsWith('eyJ') &&
          _fallbackApiKey.isNotEmpty &&
          _fallbackApiKey != cred) {
        uri = _buildUri(
          path,
          queryParameters: queryParameters,
          credentialOverride: _fallbackApiKey,
        );
        headers = _authHeaders(
          includeContentType: true,
          credentialOverride: _fallbackApiKey,
        );
        response = await _client
            .post(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 12));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          _preferFallbackApiKey = true;
        }
      }
      final decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decoded is Map<String, dynamic>) {
        return decoded;
      }
      final statusMsg =
          decoded is Map ? decoded['status_message']?.toString() : null;
      throw TmdbAuthException(
        statusMsg ?? 'TMDB rejected the request (HTTP ${response.statusCode}).',
      );
    } on TmdbAuthException {
      rethrow;
    } catch (e) {
      debugPrint('TMDB POST $path failed: $e');
      throw const TmdbAuthException(
        'Could not reach TMDB. Check your internet connection and try again.',
      );
    }
  }

  Future<Map<int, String>> fetchGenres() async {
    if (_cachedGenres != null) return _cachedGenres!;
    final json = await _getJson('/genre/movie/list');
    if (json != null && json['genres'] is List) {
      final map = <int, String>{};
      for (final g in (json['genres'] as List)) {
        if (g is Map && g['id'] != null && g['name'] != null) {
          final id = (g['id'] as num).toInt();
          var name = g['name'].toString();
          if (name == 'Science Fiction') name = 'Sci-Fi';
          map[id] = name;
        }
      }
      if (map.isNotEmpty) {
        _cachedGenres = map;
        return map;
      }
    }
    return Map<int, String>.from(defaultGenreMap);
  }

  Future<List<Movie>> fetchTrending() async {
    final genres = await fetchGenres();
    final json = await _getJson('/trending/movie/week');
    return _parseMovieList(json, genres) ?? const [];
  }

  Future<List<Movie>> fetchPopular() async {
    final genres = await fetchGenres();
    final json = await _getJson('/movie/popular');
    return _parseMovieList(json, genres) ?? const [];
  }

  Future<List<Movie>> fetchUpcoming() async {
    final genres = await fetchGenres();
    final json = await _getJson('/movie/upcoming');
    return _parseMovieList(json, genres) ?? const [];
  }

  Future<List<Movie>> fetchRecommended() async {
    final genres = await fetchGenres();
    final json = await _getJson('/movie/top_rated');
    return _parseMovieList(json, genres) ?? const [];
  }

  Future<List<Movie>> discoverMovies({
    int? genreId,
    int? year,
    String sortBy = 'popularity.desc',
  }) async {
    final paged = await discoverMoviesPaged(
      genreId: genreId,
      year: year,
      sortBy: sortBy,
    );
    return paged.movies;
  }

  Future<PagedMoviesResult> discoverMoviesPaged({
    int? genreId,
    int? year,
    String sortBy = 'popularity.desc',
    int page = 1,
  }) async {
    final genres = await fetchGenres();
    final params = <String, String>{
      'sort_by': sortBy,
      'include_adult': 'false',
      'page': page.toString(),
      if (genreId != null) 'with_genres': genreId.toString(),
      if (year != null) 'primary_release_year': year.toString(),
    };
    final json = await _getJson('/discover/movie', queryParameters: params);
    final parsed = _parseMovieList(json, genres);
    if (parsed != null) {
      return PagedMoviesResult(
        movies: parsed,
        page: (json?['page'] as num?)?.toInt() ?? page,
        totalPages: (json?['total_pages'] as num?)?.toInt() ?? 1,
        totalResults: (json?['total_results'] as num?)?.toInt() ?? parsed.length,
      );
    }

    return const PagedMoviesResult(
      movies: [],
      page: 1,
      totalPages: 1,
      totalResults: 0,
    );
  }

  Future<List<Movie>> searchMovies(
    String query, {
    int? genreId,
    int? year,
  }) async {
    final paged = await searchMoviesPaged(
      query,
      genreId: genreId,
      year: year,
    );
    return paged.movies;
  }

  Future<PagedMoviesResult> searchMoviesPaged(
    String query, {
    int? genreId,
    int? year,
    int page = 1,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return discoverMoviesPaged(genreId: genreId, year: year, page: page);
    }

    final genres = await fetchGenres();
    final params = <String, String>{
      'query': trimmed,
      'include_adult': 'false',
      'page': page.toString(),
      if (year != null) 'primary_release_year': year.toString(),
    };
    final json = await _getJson('/search/movie', queryParameters: params);
    final parsed = _parseMovieList(json, genres);
    if (parsed != null) {
      var filtered = parsed;
      if (genreId != null) {
        final genreName = genres[genreId];
        if (genreName != null) {
          filtered =
              parsed.where((m) => m.genres.contains(genreName)).toList();
        }
      }
      return PagedMoviesResult(
        movies: filtered,
        page: (json?['page'] as num?)?.toInt() ?? page,
        totalPages: (json?['total_pages'] as num?)?.toInt() ?? 1,
        totalResults:
            (json?['total_results'] as num?)?.toInt() ?? filtered.length,
      );
    }

    return const PagedMoviesResult(
      movies: [],
      page: 1,
      totalPages: 1,
      totalResults: 0,
    );
  }

  Future<Movie> fetchMovieDetails(Movie baseMovie) async {
    if (baseMovie.tmdbId <= 0) {
      // Custom manually added local movie (negative ID) has no TMDB record.
      return baseMovie;
    }

    final cached = _detailsCache[baseMovie.tmdbId];
    if (cached != null) {
      return baseMovie.copyWith(
        title: cached.title,
        posterPath: cached.posterPath ?? baseMovie.posterPath,
        backdropPath: cached.backdropPath ?? baseMovie.backdropPath,
        releaseDate: cached.releaseDate.isNotEmpty
            ? cached.releaseDate
            : baseMovie.releaseDate,
        overview:
            cached.overview.isNotEmpty ? cached.overview : baseMovie.overview,
        voteAverage:
            cached.voteAverage > 0 ? cached.voteAverage : baseMovie.voteAverage,
        runtime: cached.runtime ?? baseMovie.runtime,
        genres: cached.genres.isNotEmpty ? cached.genres : baseMovie.genres,
        director: cached.director ?? baseMovie.director,
        cast: cached.cast.isNotEmpty ? cached.cast : baseMovie.cast,
      );
    }

    final json = await _getJson(
      '/movie/${baseMovie.tmdbId}',
      queryParameters: {'append_to_response': 'credits'},
    );
    if (json != null) {
      final detailed = Movie.fromTmdbJson(json);
      _detailsCache[baseMovie.tmdbId] = detailed;
      return baseMovie.copyWith(
        title: detailed.title,
        posterPath: detailed.posterPath ?? baseMovie.posterPath,
        backdropPath: detailed.backdropPath ?? baseMovie.backdropPath,
        releaseDate: detailed.releaseDate.isNotEmpty
            ? detailed.releaseDate
            : baseMovie.releaseDate,
        overview:
            detailed.overview.isNotEmpty ? detailed.overview : baseMovie.overview,
        voteAverage: detailed.voteAverage > 0
            ? detailed.voteAverage
            : baseMovie.voteAverage,
        runtime: detailed.runtime ?? baseMovie.runtime,
        genres: detailed.genres.isNotEmpty ? detailed.genres : baseMovie.genres,
        director: detailed.director ?? baseMovie.director,
        cast: detailed.cast.isNotEmpty ? detailed.cast : baseMovie.cast,
      );
    }
    return baseMovie;
  }

  Future<List<Movie>> fetchSimilarMovies(int tmdbId) async {
    if (tmdbId <= 0) return const [];
    final cached = _similarCache[tmdbId];
    if (cached != null) return cached;

    final genres = await fetchGenres();
    final json = await _getJson('/movie/$tmdbId/recommendations');
    final parsed = _parseMovieList(json, genres);
    if (parsed != null && parsed.isNotEmpty) {
      final list = parsed.take(10).toList();
      _similarCache[tmdbId] = list;
      return list;
    }
    return const [];
  }

  /// Validates a TMDB API key or Read Access Token by calling `/configuration`.
  Future<bool> validateApiKey(String key) async {
    final previous = _apiKey;
    final previousPreferFallback = _preferFallbackApiKey;
    _apiKey = normalizeKey(key);
    _preferFallbackApiKey = false;
    final json = await _getJson('/configuration');
    if (json != null && json['images'] != null) {
      _cachedGenres = null;
      return true;
    }
    _apiKey = previous;
    _preferFallbackApiKey = previousPreferFallback;
    return false;
  }

  /// Fetches TMDB Account Details (`GET /3/account` or `/3/account/{account_id}`)
  /// per https://developer.themoviedb.org/reference/account-details.
  Future<TmdbAccount> fetchAccountDetails({
    String? sessionId,
    int? accountId,
  }) async {
    final cred = _activeCredential;
    if (cred.isEmpty) {
      throw const TmdbAuthException('TMDB API key or token is required.');
    }
    final path = accountId != null ? '/account/$accountId' : '/account';
    final params = <String, String>{
      if (sessionId != null && sessionId.trim().isNotEmpty)
        'session_id': sessionId.trim(),
    };

    var uri = _buildUri(path, queryParameters: params, credentialOverride: cred);
    try {
      var response = await _client
          .get(uri, headers: _authHeaders(credentialOverride: cred))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 401 &&
          cred.startsWith('eyJ') &&
          _fallbackApiKey.isNotEmpty &&
          _fallbackApiKey != cred) {
        uri = _buildUri(
          path,
          queryParameters: params,
          credentialOverride: _fallbackApiKey,
        );
        response = await _client
            .get(
              uri,
              headers: _authHeaders(credentialOverride: _fallbackApiKey),
            )
            .timeout(const Duration(seconds: 10));
        if (response.statusCode == 200) {
          _preferFallbackApiKey = true;
        }
      }
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 && decoded is Map<String, dynamic>) {
        return TmdbAccount.fromJson(decoded, sessionId: sessionId?.trim());
      }
      final statusMsg =
          decoded is Map ? decoded['status_message']?.toString() : null;
      throw TmdbAuthException(
        statusMsg ??
            'Could not retrieve TMDB account details (HTTP ${response.statusCode}).',
      );
    } on TmdbAuthException {
      rethrow;
    } catch (e) {
      debugPrint('TMDB account details fetch failed: $e');
      throw const TmdbAuthException(
        'Could not connect to TMDB account service. Please try again.',
      );
    }
  }

  /// Signs in to TMDB using username & password via the official 3-step v3
  /// session flow and returns the user's `TmdbAccount` details.
  Future<TmdbAccount> signInWithTmdbCredentials({
    required String username,
    required String password,
  }) async {
    final cred = _activeCredential;
    if (cred.isEmpty) {
      throw const TmdbAuthException(
        'Please enter a valid TMDB API key or Read Access Token first.',
      );
    }

    // Step 1: Request Token
    var tokenUri = _buildUri(
      '/authentication/token/new',
      credentialOverride: cred,
    );
    var tokenResp = await _client
        .get(tokenUri, headers: _authHeaders(credentialOverride: cred))
        .timeout(const Duration(seconds: 10));
    if (tokenResp.statusCode == 401 &&
        cred.startsWith('eyJ') &&
        _fallbackApiKey.isNotEmpty &&
        _fallbackApiKey != cred) {
      tokenUri = _buildUri(
        '/authentication/token/new',
        credentialOverride: _fallbackApiKey,
      );
      tokenResp = await _client
          .get(
            tokenUri,
            headers: _authHeaders(credentialOverride: _fallbackApiKey),
          )
          .timeout(const Duration(seconds: 10));
      if (tokenResp.statusCode == 200) {
        _preferFallbackApiKey = true;
      }
    }
    final tokenJson = jsonDecode(tokenResp.body);
    if (tokenResp.statusCode != 200 ||
        tokenJson is! Map<String, dynamic> ||
        tokenJson['request_token'] == null) {
      final msg =
          tokenJson is Map ? tokenJson['status_message']?.toString() : null;
      throw TmdbAuthException(msg ?? 'Unable to initiate TMDB sign-in.');
    }
    final requestToken = tokenJson['request_token'].toString();

    // Step 2: Validate Request Token with TMDB username & password
    final validated = await _postJson(
      '/authentication/token/validate_with_login',
      {
        'username': username.trim(),
        'password': password,
        'request_token': requestToken,
      },
    );
    if (validated['success'] != true) {
      throw const TmdbAuthException('Invalid TMDB username or password.');
    }

    // Step 3: Exchange validated token for Session ID
    final sessionJson = await _postJson(
      '/authentication/session/new',
      {'request_token': requestToken},
    );
    final sessionId = sessionJson['session_id']?.toString() ?? '';
    if (sessionId.isEmpty) {
      throw const TmdbAuthException('Failed to create TMDB session.');
    }

    // Step 4: Fetch Account Details from /3/account
    return fetchAccountDetails(sessionId: sessionId);
  }

  List<Movie>? _parseMovieList(
    Map<String, dynamic>? json,
    Map<int, String> genres,
  ) {
    if (json == null || json['results'] is! List) return null;
    return (json['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map((m) => Movie.fromTmdbJson(m, genreMap: genres))
        .where((m) => m.tmdbId != 0)
        .toList();
  }
}
