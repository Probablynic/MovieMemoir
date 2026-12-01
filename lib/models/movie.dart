import 'dart:convert';

/// Represents a movie from TMDB and/or the local MovieMemoir database.
class Movie {
  const Movie({
    this.id,
    required this.tmdbId,
    required this.title,
    this.posterPath,
    this.backdropPath,
    this.releaseDate = '',
    this.overview = '',
    this.voteAverage = 0.0,
    this.runtime,
    this.genres = const [],
    this.director,
    this.cast = const [],
    this.watchlistStatus,
    this.dateAdded,
    this.personalRating,
  });

  static const String statusWantToWatch = 'want_to_watch';
  static const String statusWatched = 'watched';
  static const String tmdbImageBaseW500 = 'https://image.tmdb.org/t/p/w500';
  static const String tmdbImageBaseW780 = 'https://image.tmdb.org/t/p/w780';

  final int? id;
  final int tmdbId;
  final String title;
  final String? posterPath;
  final String? backdropPath;
  final String releaseDate;
  final String overview;
  final double voteAverage;
  final int? runtime;
  final List<String> genres;
  final String? director;
  final List<String> cast;
  final String? watchlistStatus;
  final DateTime? dateAdded;
  final double? personalRating;

  String get releaseYear {
    if (releaseDate.length >= 4) {
      return releaseDate.substring(0, 4);
    }
    return 'TBA';
  }

  String? get posterUrl {
    if (posterPath == null || posterPath!.isEmpty) return null;
    if (posterPath!.startsWith('http')) return posterPath;
    return '$tmdbImageBaseW500$posterPath';
  }

  String? get backdropUrl {
    final path = (backdropPath != null && backdropPath!.isNotEmpty)
        ? backdropPath
        : posterPath;
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http')) return path;
    return '$tmdbImageBaseW780$path';
  }

  String get formattedRuntime {
    final mins = runtime;
    if (mins == null || mins <= 0) return '';
    final hours = mins ~/ 60;
    final rem = mins % 60;
    if (hours == 0) return '${rem}m';
    if (rem == 0) return '${hours}h';
    return '${hours}h ${rem}m';
  }

  bool get isInWatchlist => watchlistStatus != null;
  bool get isWantToWatch => watchlistStatus == statusWantToWatch;
  bool get isWatched => watchlistStatus == statusWatched;

  factory Movie.fromTmdbJson(
    Map<String, dynamic> json, {
    Map<int, String>? genreMap,
  }) {
    final List<String> parsedGenres = [];
    if (json['genres'] is List) {
      for (final item in (json['genres'] as List)) {
        if (item is Map && item['name'] != null) {
          parsedGenres.add(item['name'].toString());
        } else if (item is String) {
          parsedGenres.add(item);
        }
      }
    } else if (json['genre_ids'] is List && genreMap != null) {
      for (final id in (json['genre_ids'] as List)) {
        final name = genreMap[id is int ? id : int.tryParse(id.toString()) ?? -1];
        if (name != null) parsedGenres.add(name);
      }
    }

    String? parsedDirector;
    final List<String> parsedCast = [];
    final credits = json['credits'];
    if (credits is Map<String, dynamic>) {
      final crew = credits['crew'];
      if (crew is List) {
        for (final member in crew) {
          if (member is Map && member['job'] == 'Director') {
            parsedDirector = member['name']?.toString();
            break;
          }
        }
      }
      final castList = credits['cast'];
      if (castList is List) {
        for (final actor in castList.take(10)) {
          if (actor is Map && actor['name'] != null) {
            final name = actor['name'].toString();
            final character = actor['character']?.toString();
            if (character != null && character.isNotEmpty) {
              parsedCast.add('$name ($character)');
            } else {
              parsedCast.add(name);
            }
          }
        }
      }
    }

    return Movie(
      tmdbId: (json['id'] as num?)?.toInt() ?? 0,
      title: (json['title'] ?? json['original_title'] ?? 'Untitled').toString(),
      posterPath: json['poster_path']?.toString(),
      backdropPath: json['backdrop_path']?.toString(),
      releaseDate: (json['release_date'] ?? '').toString(),
      overview: (json['overview'] ?? '').toString(),
      voteAverage: (json['vote_average'] as num?)?.toDouble() ?? 0.0,
      runtime: (json['runtime'] as num?)?.toInt(),
      genres: parsedGenres,
      director: parsedDirector,
      cast: parsedCast,
    );
  }

  factory Movie.fromDbMap(Map<String, dynamic> map) {
    List<String> decodeList(dynamic raw) {
      if (raw == null) return const [];
      if (raw is String && raw.isNotEmpty) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            return decoded.map((e) => e.toString()).toList();
          }
        } catch (_) {
          return raw
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
        }
      }
      return const [];
    }

    return Movie(
      id: (map['movie_db_id'] ?? map['id']) as int?,
      tmdbId: (map['tmdb_id'] as num).toInt(),
      title: (map['title'] ?? 'Untitled').toString(),
      posterPath: map['poster_path']?.toString(),
      backdropPath: map['backdrop_path']?.toString(),
      releaseDate: (map['release_date'] ?? '').toString(),
      overview: (map['overview'] ?? '').toString(),
      voteAverage: (map['vote_average'] as num?)?.toDouble() ?? 0.0,
      runtime: (map['runtime'] as num?)?.toInt(),
      genres: decodeList(map['genres']),
      director: map['director']?.toString(),
      cast: decodeList(map['cast_list']),
      watchlistStatus: map['status']?.toString(),
      dateAdded: map['date_added'] != null
          ? DateTime.tryParse(map['date_added'].toString())
          : null,
      personalRating: (map['personal_rating'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toDbMap() {
    return {
      if (id != null) 'id': id,
      'tmdb_id': tmdbId,
      'title': title,
      'poster_path': posterPath,
      'backdrop_path': backdropPath,
      'release_date': releaseDate,
      'overview': overview,
      'vote_average': voteAverage,
      'runtime': runtime,
      'genres': jsonEncode(genres),
      'director': director,
      'cast_list': jsonEncode(cast),
    };
  }

  Movie copyWith({
    int? id,
    int? tmdbId,
    String? title,
    String? posterPath,
    String? backdropPath,
    String? releaseDate,
    String? overview,
    double? voteAverage,
    int? runtime,
    List<String>? genres,
    String? director,
    List<String>? cast,
    String? watchlistStatus,
    bool clearWatchlistStatus = false,
    DateTime? dateAdded,
    double? personalRating,
    bool clearPersonalRating = false,
  }) {
    return Movie(
      id: id ?? this.id,
      tmdbId: tmdbId ?? this.tmdbId,
      title: title ?? this.title,
      posterPath: posterPath ?? this.posterPath,
      backdropPath: backdropPath ?? this.backdropPath,
      releaseDate: releaseDate ?? this.releaseDate,
      overview: overview ?? this.overview,
      voteAverage: voteAverage ?? this.voteAverage,
      runtime: runtime ?? this.runtime,
      genres: genres ?? this.genres,
      director: director ?? this.director,
      cast: cast ?? this.cast,
      watchlistStatus: clearWatchlistStatus
          ? null
          : (watchlistStatus ?? this.watchlistStatus),
      dateAdded: dateAdded ?? this.dateAdded,
      personalRating: clearPersonalRating
          ? null
          : (personalRating ?? this.personalRating),
    );
  }
}
