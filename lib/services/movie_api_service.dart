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

/// Handles movie discovery, global search, account details, and details retrieval
/// via TMDB API v3/v4, with a curated real-poster fallback catalog when unconfigured.
class MovieApiService {
  MovieApiService({
    http.Client? client,
    String apiKey = '',
  })  : _client = client ?? http.Client(),
        _apiKey = apiKey;

  static const String _baseUrl = 'https://api.themoviedb.org/3';

  final http.Client _client;
  String _apiKey;
  Map<int, String>? _cachedGenres;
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

  void updateApiKey(String key) {
    final normalized = normalizeKey(key);
    if (_apiKey != normalized) {
      _cachedGenres = null;
    }
    _apiKey = normalized;
  }

  bool get hasApiKey => _apiKey.isNotEmpty;

  Map<String, String> _authHeaders({bool includeContentType = false}) {
    final isBearer = _apiKey.startsWith('eyJ');
    return {
      'Accept': 'application/json',
      if (includeContentType) 'Content-Type': 'application/json',
      if (isBearer) 'Authorization': 'Bearer $_apiKey',
    };
  }

  Uri _buildUri(String path, {Map<String, String>? queryParameters}) {
    final isBearer = _apiKey.startsWith('eyJ');
    final params = <String, String>{
      'language': 'en-US',
      ...?queryParameters,
      if (!isBearer) 'api_key': _apiKey,
    };
    return Uri.parse('$_baseUrl$path').replace(queryParameters: params);
  }

  Future<Map<String, dynamic>?> _getJson(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    if (_apiKey.isEmpty) {
      lastResponseUsedFallback = true;
      return null;
    }

    final uri = _buildUri(path, queryParameters: queryParameters);
    final headers = _authHeaders();

    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        lastResponseUsedFallback = false;
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      debugPrint('TMDB GET $path returned HTTP ${response.statusCode}');
    } catch (e) {
      debugPrint('TMDB GET $path failed: $e');
    }
    lastResponseUsedFallback = true;
    return null;
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> body, {
    Map<String, String>? queryParameters,
  }) async {
    if (_apiKey.isEmpty) {
      throw const TmdbAuthException('TMDB API key is required.');
    }

    final uri = _buildUri(path, queryParameters: queryParameters);
    final headers = _authHeaders(includeContentType: true);

    try {
      final response = await _client
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 12));
      final decoded = jsonDecode(response.body);
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decoded is Map<String, dynamic>) {
        return decoded;
      }
      final statusMsg = decoded is Map ? decoded['status_message']?.toString() : null;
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
    _cachedGenres = Map<int, String>.from(defaultGenreMap);
    return _cachedGenres!;
  }

  Future<List<Movie>> fetchTrending() async {
    final genres = await fetchGenres();
    final json = await _getJson('/trending/movie/week');
    final parsed = _parseMovieList(json, genres);
    if (parsed != null) return parsed;
    return _curatedCatalog.take(8).toList();
  }

  Future<List<Movie>> fetchPopular() async {
    final genres = await fetchGenres();
    final json = await _getJson('/movie/popular');
    final parsed = _parseMovieList(json, genres);
    if (parsed != null) return parsed;
    return List<Movie>.from(_curatedCatalog.reversed.take(8));
  }

  Future<List<Movie>> fetchUpcoming() async {
    final genres = await fetchGenres();
    final json = await _getJson('/movie/upcoming');
    final parsed = _parseMovieList(json, genres);
    if (parsed != null) return parsed;
    return _curatedCatalog
        .where((m) => (int.tryParse(m.releaseYear) ?? 0) >= 2022)
        .toList();
  }

  Future<List<Movie>> fetchRecommended() async {
    final genres = await fetchGenres();
    final json = await _getJson('/movie/top_rated');
    final parsed = _parseMovieList(json, genres);
    if (parsed != null) return parsed;
    final copy = List<Movie>.from(_curatedCatalog)
      ..sort((a, b) => b.voteAverage.compareTo(a.voteAverage));
    return copy.take(8).toList();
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

    final fallback = _filterCurated(genreId: genreId, year: year);
    return PagedMoviesResult(
      movies: fallback,
      page: 1,
      totalPages: 1,
      totalResults: fallback.length,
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
        totalResults: (json?['total_results'] as num?)?.toInt() ?? filtered.length,
      );
    }

    final fallback = _filterCurated(query: trimmed, genreId: genreId, year: year);
    return PagedMoviesResult(
      movies: fallback,
      page: 1,
      totalPages: 1,
      totalResults: fallback.length,
    );
  }

  Future<Movie> fetchMovieDetails(Movie baseMovie) async {
    final json = await _getJson(
      '/movie/${baseMovie.tmdbId}',
      queryParameters: {'append_to_response': 'credits'},
    );
    if (json != null) {
      final detailed = Movie.fromTmdbJson(json);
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

    final match = _curatedCatalog.cast<Movie?>().firstWhere(
          (m) => m?.tmdbId == baseMovie.tmdbId,
          orElse: () => null,
        );
    if (match != null) {
      return baseMovie.copyWith(
        runtime: match.runtime,
        director: match.director,
        cast: match.cast,
        genres: match.genres.isNotEmpty ? match.genres : baseMovie.genres,
        overview: baseMovie.overview.isNotEmpty ? baseMovie.overview : match.overview,
      );
    }
    return baseMovie;
  }

  Future<List<Movie>> fetchSimilarMovies(int tmdbId) async {
    final genres = await fetchGenres();
    final json = await _getJson('/movie/$tmdbId/recommendations');
    final parsed = _parseMovieList(json, genres);
    if (parsed != null && parsed.isNotEmpty) return parsed.take(10).toList();

    return _curatedCatalog.where((m) => m.tmdbId != tmdbId).take(6).toList();
  }

  /// Validates a TMDB API key or Read Access Token by calling `/configuration`.
  Future<bool> validateApiKey(String key) async {
    final previous = _apiKey;
    _apiKey = normalizeKey(key);
    final json = await _getJson('/configuration');
    if (json != null && json['images'] != null) {
      _cachedGenres = null;
      return true;
    }
    _apiKey = previous;
    return false;
  }

  /// Fetches TMDB Account Details (`GET /3/account` or `/3/account/{account_id}`)
  /// per https://developer.themoviedb.org/reference/account-details.
  Future<TmdbAccount> fetchAccountDetails({
    String? sessionId,
    int? accountId,
  }) async {
    if (_apiKey.isEmpty) {
      throw const TmdbAuthException('TMDB API key or token is required.');
    }
    final path = accountId != null ? '/account/$accountId' : '/account';
    final params = <String, String>{
      if (sessionId != null && sessionId.trim().isNotEmpty)
        'session_id': sessionId.trim(),
    };

    final uri = _buildUri(path, queryParameters: params);
    try {
      final response = await _client
          .get(uri, headers: _authHeaders())
          .timeout(const Duration(seconds: 10));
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
    if (_apiKey.isEmpty) {
      throw const TmdbAuthException(
        'Please enter a valid TMDB API key or Read Access Token first.',
      );
    }

    // Step 1: Request Token
    final tokenUri = _buildUri('/authentication/token/new');
    final tokenResp = await _client
        .get(tokenUri, headers: _authHeaders())
        .timeout(const Duration(seconds: 10));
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

  List<Movie> _filterCurated({
    String? query,
    int? genreId,
    int? year,
  }) {
    final genreName = genreId != null ? defaultGenreMap[genreId] : null;
    final q = query?.toLowerCase();
    return _curatedCatalog.where((movie) {
      if (q != null && q.isNotEmpty) {
        final matchesTitle = movie.title.toLowerCase().contains(q);
        final matchesDirector =
            (movie.director ?? '').toLowerCase().contains(q);
        final matchesGenre =
            movie.genres.any((g) => g.toLowerCase().contains(q));
        if (!matchesTitle && !matchesDirector && !matchesGenre) {
          return false;
        }
      }
      if (genreName != null && !movie.genres.contains(genreName)) {
        return false;
      }
      if (year != null && movie.releaseYear != year.toString()) {
        return false;
      }
      return true;
    }).toList();
  }

  /// Real TMDB movie IDs & poster paths used when offline or before a user enters
  /// their TMDB API key in Settings.
  static const List<Movie> _curatedCatalog = [
    Movie(
      tmdbId: 693134,
      title: 'Dune: Part Two',
      posterPath: '/1pdfLvkbY9ohJlCjQH2CZjjYVvJ.jpg',
      backdropPath: '/xOMo8BRK7PfcJv9JCnx7s5hj0PX.jpg',
      releaseDate: '2024-02-27',
      overview:
          'Follow the mythic journey of Paul Atreides as he unites with Chani and the Fremen while on a path of revenge against the conspirators who destroyed his family.',
      voteAverage: 8.2,
      runtime: 167,
      genres: ['Sci-Fi', 'Adventure', 'Drama'],
      director: 'Denis Villeneuve',
      cast: [
        'Timothée Chalamet (Paul Atreides)',
        'Zendaya (Chani)',
        'Rebecca Ferguson (Lady Jessica)',
        'Javier Bardem (Stilgar)',
      ],
    ),
    Movie(
      tmdbId: 157336,
      title: 'Interstellar',
      posterPath: '/gEU2QniE6E77NI6lCU6MxlNBvIx.jpg',
      backdropPath: '/xJHokMbljvjADYdit5fK5VQsXEG.jpg',
      releaseDate: '2014-11-05',
      overview:
          'The adventures of a group of explorers who make use of a newly discovered wormhole to surpass the limitations on human space travel and conquer the vast distances involved in an interstellar voyage.',
      voteAverage: 8.4,
      runtime: 169,
      genres: ['Adventure', 'Drama', 'Sci-Fi'],
      director: 'Christopher Nolan',
      cast: [
        'Matthew McConaughey (Cooper)',
        'Anne Hathaway (Brand)',
        'Jessica Chastain (Murph)',
        'Michael Caine (Professor Brand)',
      ],
    ),
    Movie(
      tmdbId: 496243,
      title: 'Parasite',
      posterPath: '/7IiTTgloJzvGI1TAYymCfbfl3vT.jpg',
      backdropPath: '/TU9NIjwzjoKPwQHoHshkFcQUCG.jpg',
      releaseDate: '2019-05-30',
      overview:
          'All unemployed, Ki-taek\'s family takes peculiar interest in the wealthy and glamorous Parks for their livelihood until they get entangled in an unexpected incident.',
      voteAverage: 8.5,
      runtime: 133,
      genres: ['Comedy', 'Thriller', 'Drama'],
      director: 'Bong Joon-ho',
      cast: [
        'Song Kang-ho (Kim Ki-taek)',
        'Lee Sun-kyun (Park Dong-ik)',
        'Cho Yeo-jeong (Choi Yeon-gyo)',
        'Choi Woo-shik (Kim Ki-woo)',
      ],
    ),
    Movie(
      tmdbId: 666277,
      title: 'Past Lives',
      posterPath: '/k3waqVXSnvCZWfJYNtdamTgTtTA.jpg',
      backdropPath: '/7gFEPIc4h4tK0N2lE0j4jT2x2vL.jpg',
      releaseDate: '2023-06-02',
      overview:
          'Nora and Hae Sung, two deeply connected childhood friends, are wrest apart after Nora\'s family emigrates from South Korea. Two decades later, they are reunited in New York for one fateful week.',
      voteAverage: 7.8,
      runtime: 106,
      genres: ['Drama', 'Romance'],
      director: 'Celine Song',
      cast: [
        'Greta Lee (Nora Moon)',
        'Teo Yoo (Hae Sung)',
        'John Magaro (Arthur)',
      ],
    ),
    Movie(
      tmdbId: 129,
      title: 'Spirited Away',
      posterPath: '/39wmItIWsg5sZMyRUHLkWBcuVCM.jpg',
      backdropPath: '/Ab8mkHmkYADjU7wQiOkia9BzGvS.jpg',
      releaseDate: '2001-07-20',
      overview:
          'A young girl, Chihiro, becomes trapped in a strange new world of spirits. When her parents undergo a mysterious transformation, she must call upon the courage she never knew she had to free her family.',
      voteAverage: 8.5,
      runtime: 125,
      genres: ['Animation', 'Family', 'Fantasy'],
      director: 'Hayao Miyazaki',
      cast: [
        'Rumi Hiiragi (Chihiro Ogino)',
        'Miyu Irino (Haku)',
        'Mari Natsuki (Yubaba)',
      ],
    ),
    Movie(
      tmdbId: 545611,
      title: 'Everything Everywhere All at Once',
      posterPath: '/w3LxiVYdWWRvEVdn5RYq6jIqkb1.jpg',
      backdropPath: '/fIwiFha3WPu5nHkBeEM4GzEk8V1.jpg',
      releaseDate: '2022-03-24',
      overview:
          'An aging Chinese immigrant is swept up in an insane adventure, where she alone can save what\'s important to her by connecting with the lives she could have led in other universes.',
      voteAverage: 7.8,
      runtime: 140,
      genres: ['Action', 'Adventure', 'Sci-Fi', 'Comedy'],
      director: 'Daniel Kwan, Daniel Scheinert',
      cast: [
        'Michelle Yeoh (Evelyn Wang)',
        'Ke Huy Quan (Waymond Wang)',
        'Stephanie Hsu (Joy Wang)',
        'Jamie Lee Curtis (Deirdre)',
      ],
    ),
    Movie(
      tmdbId: 120467,
      title: 'The Grand Budapest Hotel',
      posterPath: '/eWdyYQreja6JGCzqHWXpWHDrrPo.jpg',
      backdropPath: '/xsnH6u6r9m6qQ7v3uY0d8A4nQ3k.jpg',
      releaseDate: '2014-02-26',
      overview:
          'The Grand Budapest Hotel tells of a legendary concierge at a famous European hotel between the wars and his friendship with a young employee who becomes his trusted protégé.',
      voteAverage: 8.1,
      runtime: 100,
      genres: ['Comedy', 'Drama'],
      director: 'Wes Anderson',
      cast: [
        'Ralph Fiennes (M. Gustave)',
        'Tony Revolori (Zero Moustafa)',
        'Saoirse Ronan (Agatha)',
      ],
    ),
    Movie(
      tmdbId: 313369,
      title: 'La La Land',
      posterPath: '/uDO8zWDhfWwoFdKS4fzkUJt0Rf0.jpg',
      backdropPath: '/nadTlnTE6DdgmYsN4iWc2a2wiaI.jpg',
      releaseDate: '2016-11-29',
      overview:
          'Mia, an aspiring actress, serves lattes to movie stars in between auditions and Sebastian, a jazz musician, scrapes by playing cocktail party gigs in dingy bars.',
      voteAverage: 7.9,
      runtime: 129,
      genres: ['Comedy', 'Drama', 'Romance', 'Music'],
      director: 'Damien Chazelle',
      cast: [
        'Ryan Gosling (Sebastian)',
        'Emma Stone (Mia)',
        'John Legend (Keith)',
      ],
    ),
    Movie(
      tmdbId: 493922,
      title: 'Hereditary',
      posterPath: '/hjlZSXM86wJrfBx5VKfhakyyZQO.jpg',
      backdropPath: '/4m6d5qV4E4cU2nD7m4i6l2X4gZ.jpg',
      releaseDate: '2018-06-07',
      overview:
          'When Ellen, the matriarch of the Graham family, passes away, her daughter\'s family begins to unravel cryptic and increasingly terrifying secrets about their ancestry.',
      voteAverage: 7.3,
      runtime: 128,
      genres: ['Horror', 'Mystery', 'Thriller'],
      director: 'Ari Aster',
      cast: [
        'Toni Collette (Annie Graham)',
        'Alex Wolff (Peter Graham)',
        'Milly Shapiro (Charlie Graham)',
      ],
    ),
    Movie(
      tmdbId: 872585,
      title: 'Oppenheimer',
      posterPath: '/8Gxv8gSFCU0XGDykEGv7zR1n2ua.jpg',
      backdropPath: '/fm6KqXpk3M2HVveHwCrBSSBaO0V.jpg',
      releaseDate: '2023-07-19',
      overview:
          'The story of J. Robert Oppenheimer\'s role in the development of the atomic bomb during World War II.',
      voteAverage: 8.1,
      runtime: 181,
      genres: ['Drama', 'History'],
      director: 'Christopher Nolan',
      cast: [
        'Cillian Murphy (J. Robert Oppenheimer)',
        'Emily Blunt (Kitty Oppenheimer)',
        'Robert Downey Jr. (Lewis Strauss)',
      ],
    ),
    Movie(
      tmdbId: 329865,
      title: 'Arrival',
      posterPath: '/x2FJsf1ElAgr63Y3PNPtJrcmpoe.jpg',
      backdropPath: '/yIZ1xendyqKvY3FGeeUYUd5X9Mm.jpg',
      releaseDate: '2016-11-10',
      overview:
          'Taking place after alien crafts land around the world, an expert linguist is recruited by the military to determine whether they come in peace or are a threat.',
      voteAverage: 7.6,
      runtime: 116,
      genres: ['Drama', 'Sci-Fi', 'Mystery'],
      director: 'Denis Villeneuve',
      cast: [
        'Amy Adams (Louise Banks)',
        'Jeremy Renner (Ian Donnelly)',
        'Forest Whitaker (Colonel Weber)',
      ],
    ),
    Movie(
      tmdbId: 569094,
      title: 'Spider-Man: Across the Spider-Verse',
      posterPath: '/8Vt6mWEReuy4Of61Lnj5Xj704m8.jpg',
      backdropPath: '/4HodYYKEIsGOdinkGi2Ucz6X9i0.jpg',
      releaseDate: '2023-05-31',
      overview:
          'After reuniting with Gwen Stacy, Brooklyn\'s full-time, friendly neighborhood Spider-Man is catapulted across the Multiverse, where he encounters the Spider Society.',
      voteAverage: 8.4,
      runtime: 140,
      genres: ['Animation', 'Action', 'Adventure', 'Sci-Fi'],
      director: 'Joaquim Dos Santos',
      cast: [
        'Shameik Moore (Miles Morales)',
        'Hailee Steinfeld (Gwen Stacy)',
        'Oscar Isaac (Miguel O\'Hara)',
      ],
    ),
    Movie(
      tmdbId: 843,
      title: 'In the Mood for Love',
      posterPath: '/iYypPT4bhqXfq1b6EnmxvRt6b2Y.jpg',
      backdropPath: '/4d3G8W0i2fE8A7I5iO4F8yW6wM.jpg',
      releaseDate: '2000-09-29',
      overview:
          'Two neighbors become intimate after both suspect extramarital activities of their spouses. However, they agree to keep their bond platonic so as not to commit similar wrongs.',
      voteAverage: 8.1,
      runtime: 99,
      genres: ['Drama', 'Romance'],
      director: 'Wong Kar-wai',
      cast: [
        'Tony Leung Chiu-wai (Chow Mo-wan)',
        'Maggie Cheung (Su Li-zhen)',
      ],
    ),
    Movie(
      tmdbId: 1184918,
      title: 'The Wild Robot',
      posterPath: '/wTnV3PCVW5O92JMrFvvrRcV39RU.jpg',
      backdropPath: '/4zlOPT9CrtIX05bBIkYxNZsm5zN.jpg',
      releaseDate: '2024-09-12',
      overview:
          'After a shipwreck, an intelligent robot called Roz is stranded on an uninhabited island. To survive the harsh environment, Roz bonds with the island\'s animals and cares for an orphaned baby goose.',
      voteAverage: 8.4,
      runtime: 102,
      genres: ['Animation', 'Sci-Fi', 'Family'],
      director: 'Chris Sanders',
      cast: [
        'Lupita Nyong\'o (Roz)',
        'Pedro Pascal (Fink)',
        'Kit Connor (Brightbill)',
      ],
    ),
  ];
}
