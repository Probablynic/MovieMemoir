import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/models/movie_collection.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Manages local persistence for movies, watchlist, diary entries, and collections.
/// Uses SQLite (`sqflite`) on mobile/desktop and `SharedPreferences` JSON storage on Web.
class DatabaseService {
  DatabaseService({
    DatabaseFactory? databaseFactoryOverride,
    String? databasePathOverride,
  })  : _databaseFactoryOverride = databaseFactoryOverride,
        _databasePathOverride = databasePathOverride;

  static const String _webStorageKey = 'mm_web_database_v1';

  final DatabaseFactory? _databaseFactoryOverride;
  final String? _databasePathOverride;
  Database? _db;

  bool get _useWebStore => kIsWeb && _databaseFactoryOverride == null;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _openDatabase();
    return _db!;
  }

  Future<Database> _openDatabase() async {
    final factory = _databaseFactoryOverride ?? databaseFactory;
    final path = _databasePathOverride ??
        p.join(await getDatabasesPath(), 'movie_memoir.db');

    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE movies (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              tmdb_id INTEGER UNIQUE NOT NULL,
              title TEXT NOT NULL,
              poster_path TEXT,
              backdrop_path TEXT,
              release_date TEXT,
              overview TEXT,
              vote_average REAL,
              runtime INTEGER,
              genres TEXT,
              director TEXT,
              cast_list TEXT
            )
          ''');

          await db.execute('''
            CREATE TABLE watchlist (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              movie_id INTEGER UNIQUE NOT NULL,
              status TEXT NOT NULL,
              date_added TEXT NOT NULL,
              personal_rating REAL,
              FOREIGN KEY (movie_id) REFERENCES movies (id) ON DELETE CASCADE
            )
          ''');

          await db.execute('''
            CREATE TABLE diary_entries (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              movie_id INTEGER NOT NULL,
              watch_date TEXT NOT NULL,
              rating REAL NOT NULL,
              review TEXT NOT NULL,
              mood TEXT NOT NULL,
              photo_paths TEXT NOT NULL,
              created_at TEXT NOT NULL,
              FOREIGN KEY (movie_id) REFERENCES movies (id) ON DELETE CASCADE
            )
          ''');

          await db.execute('''
            CREATE TABLE collections (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              collection_name TEXT NOT NULL,
              description TEXT NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE collection_movies (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              collection_id INTEGER NOT NULL,
              movie_id INTEGER NOT NULL,
              FOREIGN KEY (collection_id) REFERENCES collections (id) ON DELETE CASCADE,
              FOREIGN KEY (movie_id) REFERENCES movies (id) ON DELETE CASCADE,
              UNIQUE (collection_id, movie_id)
            )
          ''');
        },
      ),
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  // ---------------------------------------------------------------------------
  // Web JSON storage helpers (used when running in Chrome / Web)
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> _loadWebStore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webStorageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
      } catch (_) {}
    }
    return {
      'nextId': 1,
      'movies': <Map<String, dynamic>>[],
      'watchlist': <Map<String, dynamic>>[],
      'diary_entries': <Map<String, dynamic>>[],
      'collections': <Map<String, dynamic>>[],
      'collection_movies': <Map<String, dynamic>>[],
    };
  }

  Future<void> _saveWebStore(Map<String, dynamic> store) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_webStorageKey, jsonEncode(store));
  }

  int _nextWebId(Map<String, dynamic> store) {
    final current = (store['nextId'] as num?)?.toInt() ?? 1;
    store['nextId'] = current + 1;
    return current;
  }

  List<Map<String, dynamic>> _webTable(
    Map<String, dynamic> store,
    String key,
  ) {
    final raw = store[key];
    if (raw is List) {
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  int _upsertWebMovie(Map<String, dynamic> store, Movie movie) {
    final movies = _webTable(store, 'movies');
    final idx = movies.indexWhere((m) => m['tmdb_id'] == movie.tmdbId);
    final data = movie.toDbMap()..remove('id');

    if (idx == -1) {
      final newId = _nextWebId(store);
      movies.add({'id': newId, ...data});
      store['movies'] = movies;
      return newId;
    }

    final existing = movies[idx];
    final existingId = (existing['id'] as num).toInt();
    if ((movie.runtime == null || movie.runtime == 0) &&
        existing['runtime'] != null) {
      data['runtime'] = existing['runtime'];
    }
    if ((movie.director == null || movie.director!.isEmpty) &&
        existing['director'] != null) {
      data['director'] = existing['director'];
    }
    if (movie.cast.isEmpty && existing['cast_list'] != null) {
      data['cast_list'] = existing['cast_list'];
    }
    if (movie.genres.isEmpty && existing['genres'] != null) {
      data['genres'] = existing['genres'];
    }
    movies[idx] = {'id': existingId, ...data};
    store['movies'] = movies;
    return existingId;
  }

  // ---------------------------------------------------------------------------
  // Public CRUD API
  // ---------------------------------------------------------------------------

  /// Generates a unique negative local `tmdb_id` for manually entered movies.
  int generateLocalMovieTmdbId() => -DateTime.now().microsecondsSinceEpoch;

  /// Inserts or updates a movie record by `tmdb_id` and returns its local `id`.
  Future<int> upsertMovie(Movie movie) async {
    if (movie.title.trim().isEmpty) {
      throw ArgumentError('Movie title cannot be empty.');
    }
    if (_useWebStore) {
      final store = await _loadWebStore();
      final id = _upsertWebMovie(store, movie);
      await _saveWebStore(store);
      return id;
    }

    final db = await database;
    final existing = await db.query(
      'movies',
      where: 'tmdb_id = ?',
      whereArgs: [movie.tmdbId],
      limit: 1,
    );

    final data = movie.toDbMap()..remove('id');
    if (existing.isEmpty) {
      return db.insert('movies', data);
    }

    final existingRow = existing.first;
    final existingId = existingRow['id'] as int;
    if ((movie.runtime == null || movie.runtime == 0) &&
        existingRow['runtime'] != null) {
      data['runtime'] = existingRow['runtime'];
    }
    if ((movie.director == null || movie.director!.isEmpty) &&
        existingRow['director'] != null) {
      data['director'] = existingRow['director'];
    }
    if (movie.cast.isEmpty && existingRow['cast_list'] != null) {
      data['cast_list'] = existingRow['cast_list'];
    }
    if (movie.genres.isEmpty && existingRow['genres'] != null) {
      data['genres'] = existingRow['genres'];
    }

    await db.update(
      'movies',
      data,
      where: 'id = ?',
      whereArgs: [existingId],
    );
    return existingId;
  }

  Future<List<Movie>> getWatchlistMovies() async {
    if (_useWebStore) {
      final store = await _loadWebStore();
      final movies = _webTable(store, 'movies');
      final watchlist = _webTable(store, 'watchlist')
        ..sort(
          (a, b) => (b['date_added'] ?? '')
              .toString()
              .compareTo((a['date_added'] ?? '').toString()),
        );
      final diary = _webTable(store, 'diary_entries');

      final List<Movie> result = [];
      for (final w in watchlist) {
        final movieId = (w['movie_id'] as num).toInt();
        final m = movies.cast<Map<String, dynamic>?>().firstWhere(
              (row) => row?['id'] == movieId,
              orElse: () => null,
            );
        if (m == null) continue;

        double? avgDiaryRating;
        final movieDiaries = diary.where((d) => d['movie_id'] == movieId).toList();
        if (movieDiaries.isNotEmpty) {
          final sum = movieDiaries.fold<double>(
            0.0,
            (acc, d) => acc + ((d['rating'] as num?)?.toDouble() ?? 0.0),
          );
          avgDiaryRating = sum / movieDiaries.length;
        }

        result.add(
          Movie.fromDbMap({
            ...m,
            'movie_db_id': m['id'],
            'status': w['status'],
            'date_added': w['date_added'],
            'personal_rating': w['personal_rating'] ?? avgDiaryRating,
          }),
        );
      }
      return result;
    }

    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        m.id AS movie_db_id,
        m.tmdb_id,
        m.title,
        m.poster_path,
        m.backdrop_path,
        m.release_date,
        m.overview,
        m.vote_average,
        m.runtime,
        m.genres,
        m.director,
        m.cast_list,
        w.status,
        w.date_added,
        COALESCE(
          w.personal_rating,
          (SELECT AVG(d.rating) FROM diary_entries d WHERE d.movie_id = m.id)
        ) AS personal_rating
      FROM watchlist w
      INNER JOIN movies m ON m.id = w.movie_id
      ORDER BY w.date_added DESC
    ''');
    return rows.map(Movie.fromDbMap).toList();
  }

  Future<Movie> setWatchlistStatus(Movie movie, String status) async {
    final now = DateTime.now().toIso8601String();
    if (_useWebStore) {
      final store = await _loadWebStore();
      final movieId = _upsertWebMovie(store, movie);
      final watchlist = _webTable(store, 'watchlist');
      final idx = watchlist.indexWhere((w) => w['movie_id'] == movieId);
      if (idx == -1) {
        watchlist.add({
          'id': _nextWebId(store),
          'movie_id': movieId,
          'status': status,
          'date_added': now,
          'personal_rating': movie.personalRating,
        });
      } else {
        watchlist[idx]['status'] = status;
        if (movie.personalRating != null) {
          watchlist[idx]['personal_rating'] = movie.personalRating;
        }
      }
      store['watchlist'] = watchlist;
      await _saveWebStore(store);
      return movie.copyWith(
        id: movieId,
        watchlistStatus: status,
        dateAdded: DateTime.parse(now),
      );
    }

    final db = await database;
    final movieId = await upsertMovie(movie);

    final existing = await db.query(
      'watchlist',
      where: 'movie_id = ?',
      whereArgs: [movieId],
      limit: 1,
    );

    if (existing.isEmpty) {
      await db.insert('watchlist', {
        'movie_id': movieId,
        'status': status,
        'date_added': now,
        'personal_rating': movie.personalRating,
      });
    } else {
      await db.update(
        'watchlist',
        {
          'status': status,
          if (movie.personalRating != null)
            'personal_rating': movie.personalRating,
        },
        where: 'movie_id = ?',
        whereArgs: [movieId],
      );
    }

    return movie.copyWith(
      id: movieId,
      watchlistStatus: status,
      dateAdded: DateTime.parse(now),
    );
  }

  Future<void> removeFromWatchlist(int tmdbId) async {
    if (_useWebStore) {
      final store = await _loadWebStore();
      final movies = _webTable(store, 'movies');
      final movie = movies.cast<Map<String, dynamic>?>().firstWhere(
            (m) => m?['tmdb_id'] == tmdbId,
            orElse: () => null,
          );
      if (movie == null) return;
      final movieId = movie['id'];
      final watchlist = _webTable(store, 'watchlist')
        ..removeWhere((w) => w['movie_id'] == movieId);
      store['watchlist'] = watchlist;
      await _saveWebStore(store);
      return;
    }

    final db = await database;
    final rows = await db.query(
      'movies',
      columns: ['id'],
      where: 'tmdb_id = ?',
      whereArgs: [tmdbId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final movieId = rows.first['id'] as int;
    await db.delete('watchlist', where: 'movie_id = ?', whereArgs: [movieId]);
  }

  Future<void> updatePersonalRating(Movie movie, double rating) async {
    if (rating < 1.0 || rating > 5.0) {
      throw ArgumentError('Rating must be between 1.0 and 5.0.');
    }
    if (_useWebStore) {
      final store = await _loadWebStore();
      final movieId = _upsertWebMovie(store, movie);
      final watchlist = _webTable(store, 'watchlist');
      final idx = watchlist.indexWhere((w) => w['movie_id'] == movieId);
      if (idx == -1) {
        watchlist.add({
          'id': _nextWebId(store),
          'movie_id': movieId,
          'status': Movie.statusWatched,
          'date_added': DateTime.now().toIso8601String(),
          'personal_rating': rating,
        });
      } else {
        watchlist[idx]['personal_rating'] = rating;
      }
      store['watchlist'] = watchlist;
      await _saveWebStore(store);
      return;
    }

    final db = await database;
    final movieId = await upsertMovie(movie);
    final existing = await db.query(
      'watchlist',
      where: 'movie_id = ?',
      whereArgs: [movieId],
      limit: 1,
    );
    if (existing.isEmpty) {
      await db.insert('watchlist', {
        'movie_id': movieId,
        'status': Movie.statusWatched,
        'date_added': DateTime.now().toIso8601String(),
        'personal_rating': rating,
      });
    } else {
      await db.update(
        'watchlist',
        {'personal_rating': rating},
        where: 'movie_id = ?',
        whereArgs: [movieId],
      );
    }
  }

  /// Updates an existing movie's metadata, viewing status, and optional personal rating.
  Future<void> updateMovieEntry(
    Movie movie, {
    required String status,
    double? personalRating,
  }) async {
    if (movie.title.trim().isEmpty) {
      throw ArgumentError('Movie title cannot be empty.');
    }
    if (personalRating != null &&
        (personalRating < 1.0 || personalRating > 5.0)) {
      throw ArgumentError('Rating must be between 1.0 and 5.0.');
    }

    if (_useWebStore) {
      final store = await _loadWebStore();
      final movieId = _upsertWebMovie(store, movie);
      final watchlist = _webTable(store, 'watchlist');
      final idx = watchlist.indexWhere((w) => w['movie_id'] == movieId);
      if (idx == -1) {
        watchlist.add({
          'id': _nextWebId(store),
          'movie_id': movieId,
          'status': status,
          'date_added': DateTime.now().toIso8601String(),
          'personal_rating': personalRating,
        });
      } else {
        watchlist[idx]['status'] = status;
        watchlist[idx]['personal_rating'] = personalRating;
      }
      store['watchlist'] = watchlist;
      await _saveWebStore(store);
      return;
    }

    final db = await database;
    await db.transaction((txn) async {
      final existing = await txn.query(
        'movies',
        where: 'tmdb_id = ?',
        whereArgs: [movie.tmdbId],
        limit: 1,
      );
      final data = movie.toDbMap()..remove('id');
      late final int movieId;
      if (existing.isEmpty) {
        movieId = await txn.insert('movies', data);
      } else {
        movieId = existing.first['id'] as int;
        await txn.update('movies', data, where: 'id = ?', whereArgs: [movieId]);
      }

      final wRows = await txn.query(
        'watchlist',
        where: 'movie_id = ?',
        whereArgs: [movieId],
        limit: 1,
      );
      if (wRows.isEmpty) {
        await txn.insert('watchlist', {
          'movie_id': movieId,
          'status': status,
          'date_added': DateTime.now().toIso8601String(),
          'personal_rating': personalRating,
        });
      } else {
        await txn.update(
          'watchlist',
          {
            'status': status,
            'personal_rating': personalRating,
          },
          where: 'movie_id = ?',
          whereArgs: [movieId],
        );
      }
    });
  }

  Future<List<DiaryEntry>> getDiaryEntries({int? tmdbId}) async {
    if (_useWebStore) {
      final store = await _loadWebStore();
      final movies = _webTable(store, 'movies');
      final diary = _webTable(store, 'diary_entries')
        ..sort((a, b) {
          final watchCmp = (b['watch_date'] ?? '')
              .toString()
              .compareTo((a['watch_date'] ?? '').toString());
          if (watchCmp != 0) return watchCmp;
          return (b['created_at'] ?? '')
              .toString()
              .compareTo((a['created_at'] ?? '').toString());
        });

      final List<DiaryEntry> entries = [];
      for (final d in diary) {
        final m = movies.cast<Map<String, dynamic>?>().firstWhere(
              (row) => row?['id'] == d['movie_id'],
              orElse: () => null,
            );
        if (m == null) continue;
        if (tmdbId != null && m['tmdb_id'] != tmdbId) continue;

        entries.add(
          DiaryEntry.fromDbMap({
            ...d,
            'tmdb_id': m['tmdb_id'],
            'movie_title': m['title'],
            'movie_poster_path': m['poster_path'],
            'movie_release_date': m['release_date'],
          }),
        );
      }
      return entries;
    }

    final db = await database;
    final whereClause = tmdbId != null ? 'WHERE m.tmdb_id = ?' : '';
    final args = tmdbId != null ? [tmdbId] : <Object?>[];

    final rows = await db.rawQuery('''
      SELECT
        d.id,
        d.movie_id,
        d.watch_date,
        d.rating,
        d.review,
        d.mood,
        d.photo_paths,
        d.created_at,
        m.tmdb_id,
        m.title AS movie_title,
        m.poster_path AS movie_poster_path,
        m.release_date AS movie_release_date
      FROM diary_entries d
      INNER JOIN movies m ON m.id = d.movie_id
      $whereClause
      ORDER BY d.watch_date DESC, d.created_at DESC
    ''', args);

    return rows.map(DiaryEntry.fromDbMap).toList();
  }

  Future<DiaryEntry> insertDiaryEntry(Movie movie, DiaryEntry entry) async {
    if (movie.title.trim().isEmpty) {
      throw ArgumentError('Movie title cannot be empty.');
    }
    if (entry.rating < 1.0 || entry.rating > 5.0) {
      throw ArgumentError('Rating must be between 1.0 and 5.0.');
    }
    if (_useWebStore) {
      final store = await _loadWebStore();
      final movieId = _upsertWebMovie(store, movie);
      final watchlist = _webTable(store, 'watchlist');
      final wIdx = watchlist.indexWhere((w) => w['movie_id'] == movieId);
      if (wIdx == -1) {
        watchlist.add({
          'id': _nextWebId(store),
          'movie_id': movieId,
          'status': Movie.statusWatched,
          'date_added': DateTime.now().toIso8601String(),
          'personal_rating': entry.rating,
        });
      } else {
        watchlist[wIdx]['status'] = Movie.statusWatched;
        watchlist[wIdx]['personal_rating'] = entry.rating;
      }
      store['watchlist'] = watchlist;

      final newId = _nextWebId(store);
      final toInsert = entry.copyWith(movieId: movieId).toDbMap()..remove('id');
      final diary = _webTable(store, 'diary_entries')
        ..add({'id': newId, ...toInsert});
      store['diary_entries'] = diary;
      await _saveWebStore(store);

      return entry.copyWith(
        id: newId,
        movieId: movieId,
        tmdbId: movie.tmdbId,
        movieTitle: movie.title,
        moviePosterPath: movie.posterPath,
        movieReleaseDate: movie.releaseDate,
      );
    }

    final db = await database;
    final movieId = await upsertMovie(movie);

    final watchRows = await db.query(
      'watchlist',
      where: 'movie_id = ?',
      whereArgs: [movieId],
      limit: 1,
    );
    if (watchRows.isEmpty) {
      await db.insert('watchlist', {
        'movie_id': movieId,
        'status': Movie.statusWatched,
        'date_added': DateTime.now().toIso8601String(),
        'personal_rating': entry.rating,
      });
    } else {
      await db.update(
        'watchlist',
        {
          'status': Movie.statusWatched,
          'personal_rating': entry.rating,
        },
        where: 'movie_id = ?',
        whereArgs: [movieId],
      );
    }

    final toInsert = entry.copyWith(movieId: movieId).toDbMap()..remove('id');
    final newId = await db.insert('diary_entries', toInsert);
    return entry.copyWith(
      id: newId,
      movieId: movieId,
      tmdbId: movie.tmdbId,
      movieTitle: movie.title,
      moviePosterPath: movie.posterPath,
      movieReleaseDate: movie.releaseDate,
    );
  }

  Future<void> updateDiaryEntry(DiaryEntry entry) async {
    if (entry.id == null) return;
    if (_useWebStore) {
      final store = await _loadWebStore();
      final diary = _webTable(store, 'diary_entries');
      final idx = diary.indexWhere((d) => d['id'] == entry.id);
      if (idx != -1) {
        diary[idx] = {
          'id': entry.id,
          ...entry.toDbMap()..remove('id'),
        };
        store['diary_entries'] = diary;
      }
      final watchlist = _webTable(store, 'watchlist');
      final wIdx = watchlist.indexWhere((w) => w['movie_id'] == entry.movieId);
      if (wIdx != -1) {
        watchlist[wIdx]['personal_rating'] = entry.rating;
        store['watchlist'] = watchlist;
      }
      await _saveWebStore(store);
      return;
    }

    final db = await database;
    await db.update(
      'diary_entries',
      entry.toDbMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [entry.id],
    );
    await db.update(
      'watchlist',
      {'personal_rating': entry.rating},
      where: 'movie_id = ?',
      whereArgs: [entry.movieId],
    );
  }

  Future<void> deleteDiaryEntry(int entryId) async {
    if (_useWebStore) {
      final store = await _loadWebStore();
      final diary = _webTable(store, 'diary_entries')
        ..removeWhere((d) => d['id'] == entryId);
      store['diary_entries'] = diary;
      await _saveWebStore(store);
      return;
    }

    final db = await database;
    await db.delete('diary_entries', where: 'id = ?', whereArgs: [entryId]);
  }

  Future<List<MovieCollection>> getCollections() async {
    if (_useWebStore) {
      final store = await _loadWebStore();
      final movies = _webTable(store, 'movies');
      final watchlist = _webTable(store, 'watchlist');
      final colMovies = _webTable(store, 'collection_movies');
      final colRows = _webTable(store, 'collections')
        ..sort(
          (a, b) => (b['created_at'] ?? '')
              .toString()
              .compareTo((a['created_at'] ?? '').toString()),
        );

      return colRows.map((row) {
        final colId = (row['id'] as num).toInt();
        final linked = colMovies
            .where((cm) => cm['collection_id'] == colId)
            .toList()
            .reversed;
        final List<Movie> memberMovies = [];
        for (final cm in linked) {
          final m = movies.cast<Map<String, dynamic>?>().firstWhere(
                (item) => item?['id'] == cm['movie_id'],
                orElse: () => null,
              );
          if (m == null) continue;
          final w = watchlist.cast<Map<String, dynamic>?>().firstWhere(
                (item) => item?['movie_id'] == m['id'],
                orElse: () => null,
              );
          memberMovies.add(
            Movie.fromDbMap({
              ...m,
              'movie_db_id': m['id'],
              if (w != null) ...{
                'status': w['status'],
                'date_added': w['date_added'],
                'personal_rating': w['personal_rating'],
              },
            }),
          );
        }
        return MovieCollection.fromDbMap(row, movies: memberMovies);
      }).toList();
    }

    final db = await database;
    final colRows = await db.query(
      'collections',
      orderBy: 'created_at DESC',
    );

    final List<MovieCollection> collections = [];
    for (final row in colRows) {
      final colId = row['id'] as int;
      final movieRows = await db.rawQuery('''
        SELECT
          m.id AS movie_db_id,
          m.tmdb_id,
          m.title,
          m.poster_path,
          m.backdrop_path,
          m.release_date,
          m.overview,
          m.vote_average,
          m.runtime,
          m.genres,
          m.director,
          m.cast_list,
          w.status,
          w.date_added,
          w.personal_rating
        FROM collection_movies cm
        INNER JOIN movies m ON m.id = cm.movie_id
        LEFT JOIN watchlist w ON w.movie_id = m.id
        WHERE cm.collection_id = ?
        ORDER BY cm.id DESC
      ''', [colId]);

      collections.add(
        MovieCollection.fromDbMap(
          row,
          movies: movieRows.map(Movie.fromDbMap).toList(),
        ),
      );
    }
    return collections;
  }

  Future<MovieCollection> createCollection(
    String name,
    String description,
  ) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('Collection name cannot be empty.');
    }
    final now = DateTime.now();
    if (_useWebStore) {
      final store = await _loadWebStore();
      final id = _nextWebId(store);
      final collections = _webTable(store, 'collections')
        ..add({
          'id': id,
          'collection_name': name.trim(),
          'description': description.trim(),
          'created_at': now.toIso8601String(),
        });
      store['collections'] = collections;
      await _saveWebStore(store);
      return MovieCollection(
        id: id,
        name: name.trim(),
        description: description.trim(),
        createdAt: now,
      );
    }

    final db = await database;
    final id = await db.insert('collections', {
      'collection_name': name.trim(),
      'description': description.trim(),
      'created_at': now.toIso8601String(),
    });
    return MovieCollection(
      id: id,
      name: name.trim(),
      description: description.trim(),
      createdAt: now,
    );
  }

  Future<void> updateCollection(int id, String name, String description) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('Collection name cannot be empty.');
    }
    if (_useWebStore) {
      final store = await _loadWebStore();
      final collections = _webTable(store, 'collections');
      final idx = collections.indexWhere((c) => c['id'] == id);
      if (idx != -1) {
        collections[idx]['collection_name'] = name.trim();
        collections[idx]['description'] = description.trim();
        store['collections'] = collections;
        await _saveWebStore(store);
      }
      return;
    }

    final db = await database;
    await db.update(
      'collections',
      {
        'collection_name': name.trim(),
        'description': description.trim(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteCollection(int id) async {
    if (_useWebStore) {
      final store = await _loadWebStore();
      final collections = _webTable(store, 'collections')
        ..removeWhere((c) => c['id'] == id);
      final colMovies = _webTable(store, 'collection_movies')
        ..removeWhere((cm) => cm['collection_id'] == id);
      store['collections'] = collections;
      store['collection_movies'] = colMovies;
      await _saveWebStore(store);
      return;
    }

    final db = await database;
    await db.delete('collections', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> addMovieToCollection(int collectionId, Movie movie) async {
    if (_useWebStore) {
      final store = await _loadWebStore();
      final movieId = _upsertWebMovie(store, movie);
      final colMovies = _webTable(store, 'collection_movies');
      final exists = colMovies.any(
        (cm) => cm['collection_id'] == collectionId && cm['movie_id'] == movieId,
      );
      if (!exists) {
        colMovies.add({
          'id': _nextWebId(store),
          'collection_id': collectionId,
          'movie_id': movieId,
        });
        store['collection_movies'] = colMovies;
        await _saveWebStore(store);
      }
      return;
    }

    final db = await database;
    final movieId = await upsertMovie(movie);
    await db.insert(
      'collection_movies',
      {
        'collection_id': collectionId,
        'movie_id': movieId,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> removeMovieFromCollection(int collectionId, int tmdbId) async {
    if (_useWebStore) {
      final store = await _loadWebStore();
      final movies = _webTable(store, 'movies');
      final movie = movies.cast<Map<String, dynamic>?>().firstWhere(
            (m) => m?['tmdb_id'] == tmdbId,
            orElse: () => null,
          );
      if (movie == null) return;
      final colMovies = _webTable(store, 'collection_movies')
        ..removeWhere(
          (cm) =>
              cm['collection_id'] == collectionId &&
              cm['movie_id'] == movie['id'],
        );
      store['collection_movies'] = colMovies;
      await _saveWebStore(store);
      return;
    }

    final db = await database;
    final rows = await db.query(
      'movies',
      columns: ['id'],
      where: 'tmdb_id = ?',
      whereArgs: [tmdbId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final movieId = rows.first['id'] as int;
    await db.delete(
      'collection_movies',
      where: 'collection_id = ? AND movie_id = ?',
      whereArgs: [collectionId, movieId],
    );
  }

  Future<void> clearAllUserData() async {
    if (_useWebStore) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_webStorageKey);
      return;
    }

    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('collection_movies');
      await txn.delete('collections');
      await txn.delete('diary_entries');
      await txn.delete('watchlist');
      await txn.delete('movies');
    });
  }

  Future<Map<String, dynamic>> exportBackupMap() async {
    if (_useWebStore) {
      final store = await _loadWebStore();
      return {
        'version': 1,
        'exported_at': DateTime.now().toIso8601String(),
        'movies': _webTable(store, 'movies'),
        'watchlist': _webTable(store, 'watchlist'),
        'diary_entries': _webTable(store, 'diary_entries'),
        'collections': _webTable(store, 'collections'),
        'collection_movies': _webTable(store, 'collection_movies'),
      };
    }

    final db = await database;
    final movies = await db.query('movies');
    final watchlist = await db.query('watchlist');
    final diary = await db.query('diary_entries');
    final collections = await db.query('collections');
    final colMovies = await db.query('collection_movies');

    return {
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'movies': movies.map((e) => Map<String, dynamic>.from(e)).toList(),
      'watchlist': watchlist.map((e) => Map<String, dynamic>.from(e)).toList(),
      'diary_entries': diary.map((e) => Map<String, dynamic>.from(e)).toList(),
      'collections': collections.map((e) => Map<String, dynamic>.from(e)).toList(),
      'collection_movies':
          colMovies.map((e) => Map<String, dynamic>.from(e)).toList(),
    };
  }

  Future<void> restoreBackupMap(Map<String, dynamic> backup) async {
    if (backup['movies'] is! List ||
        backup['watchlist'] is! List ||
        backup['diary_entries'] is! List ||
        backup['collections'] is! List) {
      throw const FormatException('Invalid MovieMemoir backup structure.');
    }

    final moviesRaw = (backup['movies'] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final watchlistRaw = (backup['watchlist'] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final diaryRaw = (backup['diary_entries'] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final collectionsRaw = (backup['collections'] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final colMoviesRaw = (backup['collection_movies'] is List)
        ? (backup['collection_movies'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];

    if (_useWebStore) {
      var nextId = 1;
      int allocId() => nextId++;

      final movieIdMap = <int, int>{};
      final moviesOut = <Map<String, dynamic>>[];
      for (final m in moviesRaw) {
        final oldId = (m['id'] as num?)?.toInt();
        final newId = allocId();
        if (oldId != null) movieIdMap[oldId] = newId;
        moviesOut.add({...m, 'id': newId});
      }

      final watchlistOut = <Map<String, dynamic>>[];
      for (final w in watchlistRaw) {
        final mappedMovieId = movieIdMap[(w['movie_id'] as num?)?.toInt()];
        if (mappedMovieId == null) continue;
        watchlistOut.add({...w, 'id': allocId(), 'movie_id': mappedMovieId});
      }

      final diaryOut = <Map<String, dynamic>>[];
      for (final d in diaryRaw) {
        final mappedMovieId = movieIdMap[(d['movie_id'] as num?)?.toInt()];
        if (mappedMovieId == null) continue;
        diaryOut.add({...d, 'id': allocId(), 'movie_id': mappedMovieId});
      }

      final colIdMap = <int, int>{};
      final collectionsOut = <Map<String, dynamic>>[];
      for (final c in collectionsRaw) {
        final oldId = (c['id'] as num?)?.toInt();
        final newId = allocId();
        if (oldId != null) colIdMap[oldId] = newId;
        collectionsOut.add({...c, 'id': newId});
      }

      final colMoviesOut = <Map<String, dynamic>>[];
      for (final cm in colMoviesRaw) {
        final mappedColId = colIdMap[(cm['collection_id'] as num?)?.toInt()];
        final mappedMovieId = movieIdMap[(cm['movie_id'] as num?)?.toInt()];
        if (mappedColId == null || mappedMovieId == null) continue;
        colMoviesOut.add({
          'id': allocId(),
          'collection_id': mappedColId,
          'movie_id': mappedMovieId,
        });
      }

      await _saveWebStore({
        'nextId': nextId,
        'movies': moviesOut,
        'watchlist': watchlistOut,
        'diary_entries': diaryOut,
        'collections': collectionsOut,
        'collection_movies': colMoviesOut,
      });
      return;
    }

    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('collection_movies');
      await txn.delete('collections');
      await txn.delete('diary_entries');
      await txn.delete('watchlist');
      await txn.delete('movies');

      final movieIdMap = <int, int>{};
      for (final m in moviesRaw) {
        final oldId = (m['id'] as num?)?.toInt();
        final row = Map<String, dynamic>.from(m)..remove('id');
        final newId = await txn.insert('movies', row);
        if (oldId != null) movieIdMap[oldId] = newId;
      }

      for (final w in watchlistRaw) {
        final mappedMovieId = movieIdMap[(w['movie_id'] as num?)?.toInt()];
        if (mappedMovieId == null) continue;
        final row = Map<String, dynamic>.from(w)
          ..remove('id')
          ..['movie_id'] = mappedMovieId;
        await txn.insert('watchlist', row);
      }

      for (final d in diaryRaw) {
        final mappedMovieId = movieIdMap[(d['movie_id'] as num?)?.toInt()];
        if (mappedMovieId == null) continue;
        final row = Map<String, dynamic>.from(d)
          ..remove('id')
          ..['movie_id'] = mappedMovieId;
        await txn.insert('diary_entries', row);
      }

      final colIdMap = <int, int>{};
      for (final c in collectionsRaw) {
        final oldId = (c['id'] as num?)?.toInt();
        final row = Map<String, dynamic>.from(c)..remove('id');
        final newId = await txn.insert('collections', row);
        if (oldId != null) colIdMap[oldId] = newId;
      }

      for (final cm in colMoviesRaw) {
        final mappedColId = colIdMap[(cm['collection_id'] as num?)?.toInt()];
        final mappedMovieId = movieIdMap[(cm['movie_id'] as num?)?.toInt()];
        if (mappedColId == null || mappedMovieId == null) continue;
        await txn.insert(
          'collection_movies',
          {'collection_id': mappedColId, 'movie_id': mappedMovieId},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }
}
