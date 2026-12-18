import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/models/movie_collection.dart';

class FirestoreUserProfile {
  const FirestoreUserProfile({
    required this.uid,
    required this.username,
    required this.bio,
    this.email,
    this.avatarUrl,
  });

  final String uid;
  final String username;
  final String bio;
  final String? email;
  final String? avatarUrl;

  factory FirestoreUserProfile.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return FirestoreUserProfile(
      uid: doc.id,
      username: (data['username'] ?? '').toString(),
      bio: (data['bio'] ?? '').toString(),
      email: data['email']?.toString(),
      avatarUrl: data['avatar_url']?.toString(),
    );
  }
}

class FirestoreWatchlistRow {
  const FirestoreWatchlistRow({
    required this.tmdbId,
    required this.status,
    required this.dateAdded,
    this.personalRating,
  });

  final int tmdbId;
  final String status;
  final String dateAdded;
  final double? personalRating;
}

class FirestoreSnapshot {
  const FirestoreSnapshot({
    required this.movies,
    required this.watchlistRows,
    required this.diaryEntries,
    required this.collections,
    required this.collectionMovieTmdbIds,
  });

  final List<Movie> movies;
  final List<FirestoreWatchlistRow> watchlistRows;
  final List<DiaryEntry> diaryEntries;
  final List<MovieCollection> collections;
  final Map<int, List<int>> collectionMovieTmdbIds;

  bool get isEmpty =>
      movies.isEmpty &&
      watchlistRows.isEmpty &&
      diaryEntries.isEmpty &&
      collections.isEmpty;
}

/// Syncs personal MovieMemoir data with Cloud Firestore under `users/{uid}`.
///
/// Design:
/// - No root or user `movies` collection is created because movie catalog
///   metadata comes from TMDB.
/// - `want_to_watch` and `watched` live in separate subcollections.
/// - Each user-created custom collection creates its own dedicated subcollection
///   under `users/{uid}/{subcollection_name}` alongside an index document in
///   `users/{uid}/collections/{collectionId}`.
class FirestoreSyncService {
  static const String _usersCollection = 'users';
  static const String _wantToWatchSubcollection = 'want_to_watch';
  static const String _watchedSubcollection = 'watched';
  static const String _diarySubcollection = 'diary_entries';
  static const String _collectionsSubcollection = 'collections';
  static const String _collectionMetaDocId = '_meta';

  static int _stableCollectionIdFromDocId(String docId) {
    final parsed = int.tryParse(docId);
    if (parsed != null) return parsed;
    var hash = 0x811c9dc5;
    for (final code in docId.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  static bool _isMetaDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, [
    Map<String, dynamic>? data,
  ]) {
    if (doc.id == _collectionMetaDocId) return true;
    final resolved = data ?? doc.data();
    return resolved?['_is_meta'] == true;
  }

  bool get isAvailable {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  String? get currentUid {
    if (!isAvailable) return null;
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  bool get isAuthenticated => currentUid != null && currentUid!.isNotEmpty;

  FirebaseFirestore? get _firestore {
    if (!isAvailable) return null;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  DocumentReference<Map<String, dynamic>>? _userDoc(String? uid) {
    final db = _firestore;
    final resolvedUid = uid ?? currentUid;
    if (db == null || resolvedUid == null || resolvedUid.isEmpty) return null;
    return db.collection(_usersCollection).doc(resolvedUid);
  }

  DocumentReference<Map<String, dynamic>> _requireUserDoc() {
    final db = _firestore;
    final user = isAvailable ? FirebaseAuth.instance.currentUser : null;
    if (db == null || user == null || user.uid.isEmpty) {
      throw StateError(
        'Please sign in before syncing changes to Cloud Firestore.',
      );
    }
    return db.collection(_usersCollection).doc(user.uid);
  }

  static String subcollectionNameFor(MovieCollection collection) {
    final rawId = collection.id ?? 0;
    final slug = collection.name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final safeSlug = slug.isEmpty ? 'collection' : slug;
    final boundedSlug =
        safeSlug.length > 28 ? safeSlug.substring(0, 28) : safeSlug;
    return 'custom_${boundedSlug}_$rawId';
  }

  static DateTime? _parseFirestoreDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return DateTime.tryParse(raw.toString());
  }

  /// Real-time stream of `users/{uid}` profile changes.
  Stream<FirestoreUserProfile?> watchUserProfile(String uid) {
    final userRef = _userDoc(uid);
    if (userRef == null) return const Stream<FirestoreUserProfile?>.empty();
    return userRef.snapshots().map((doc) {
      if (!doc.exists) return null;
      return FirestoreUserProfile.fromDoc(doc);
    });
  }

  /// Real-time stream emitting a complete [FirestoreSnapshot] whenever any of
  /// `want_to_watch`, `watched`, `diary_entries`, `collections`, or any active
  /// `custom_*` subcollection (e.g. `custom_comfort_movies_6`) changes.
  Stream<FirestoreSnapshot> watchUserSnapshot(String uid) {
    final userRef = _userDoc(uid);
    if (userRef == null) return const Stream<FirestoreSnapshot>.empty();

    return Stream<FirestoreSnapshot>.multi((controller) {
      QuerySnapshot<Map<String, dynamic>>? wantSnap;
      QuerySnapshot<Map<String, dynamic>>? watchedSnap;
      QuerySnapshot<Map<String, dynamic>>? diarySnap;
      QuerySnapshot<Map<String, dynamic>>? collectionsSnap;
      final Map<String, QuerySnapshot<Map<String, dynamic>>> customSnaps = {};
      final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
          customSubs = {};
      final Set<String> activeSubNames = {};
      final Set<String> failedCustomSubs = {};
      bool isDisposed = false;

      void emitIfReady() {
        if (isDisposed) return;
        if (wantSnap == null ||
            watchedSnap == null ||
            diarySnap == null ||
            collectionsSnap == null) {
          return;
        }
        for (final subName in activeSubNames) {
          if (!customSnaps.containsKey(subName) &&
              !failedCustomSubs.contains(subName)) {
            return;
          }
        }
        controller.add(
          _snapshotFromQuerySnapshots(
            wantSnap: wantSnap!,
            watchedSnap: watchedSnap!,
            diarySnap: diarySnap!,
            collectionsSnap: collectionsSnap!,
            customSnaps: customSnaps,
          ),
        );
      }

      void reconcileCustomListeners(
        QuerySnapshot<Map<String, dynamic>> colSnap,
      ) {
        final nextSubNames = <String>{};
        for (final doc in colSnap.docs) {
          final data = doc.data();
          if (_isMetaDoc(doc, data)) continue;
          final collectionId =
              (data['id'] as num?)?.toInt() ?? _stableCollectionIdFromDocId(doc.id);
          final name = (data['collection_name'] ?? 'Untitled Collection')
              .toString();
          final subName =
              data['subcollection_name']?.toString() ??
              subcollectionNameFor(
                MovieCollection(
                  id: collectionId,
                  name: name,
                  createdAt: DateTime.now(),
                ),
              );
          nextSubNames.add(subName);
        }

        final removed =
            activeSubNames.where((s) => !nextSubNames.contains(s)).toList();
        for (final subName in removed) {
          activeSubNames.remove(subName);
          failedCustomSubs.remove(subName);
          customSnaps.remove(subName);
          customSubs.remove(subName)?.cancel();
        }

        for (final subName in nextSubNames) {
          if (activeSubNames.contains(subName)) continue;
          activeSubNames.add(subName);
          failedCustomSubs.remove(subName);
          customSubs[subName] = userRef
              .collection(subName)
              .snapshots()
              .listen(
                (snap) {
                  failedCustomSubs.remove(subName);
                  customSnaps[subName] = snap;
                  emitIfReady();
                },
                onError: (Object error, StackTrace st) {
                  failedCustomSubs.add(subName);
                  if (!isDisposed) {
                    controller.addError(error, st);
                    emitIfReady();
                  }
                },
              );
        }
      }

      final coreSubs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[
        userRef.collection(_wantToWatchSubcollection).snapshots().listen(
          (snap) {
            wantSnap = snap;
            emitIfReady();
          },
          onError: (Object error, StackTrace st) {
            if (!isDisposed) controller.addError(error, st);
          },
        ),
        userRef.collection(_watchedSubcollection).snapshots().listen(
          (snap) {
            watchedSnap = snap;
            emitIfReady();
          },
          onError: (Object error, StackTrace st) {
            if (!isDisposed) controller.addError(error, st);
          },
        ),
        userRef.collection(_diarySubcollection).snapshots().listen(
          (snap) {
            diarySnap = snap;
            emitIfReady();
          },
          onError: (Object error, StackTrace st) {
            if (!isDisposed) controller.addError(error, st);
          },
        ),
        userRef.collection(_collectionsSubcollection).snapshots().listen(
          (snap) {
            collectionsSnap = snap;
            reconcileCustomListeners(snap);
            emitIfReady();
          },
          onError: (Object error, StackTrace st) {
            if (!isDisposed) controller.addError(error, st);
          },
        ),
      ];

      controller.onCancel = () async {
        isDisposed = true;
        for (final sub in coreSubs) {
          await sub.cancel();
        }
        for (final sub in customSubs.values) {
          await sub.cancel();
        }
        customSubs.clear();
      };
    });
  }

  // ---------------------------------------------------------------------------
  // User Profile (`users/{uid}`)
  // ---------------------------------------------------------------------------

  Future<FirestoreUserProfile?> getUserProfile(String uid) async {
    final userRef = _userDoc(uid);
    if (userRef == null) return null;
    final doc = await userRef.get();
    if (!doc.exists) return null;
    return FirestoreUserProfile.fromDoc(doc);
  }

  Future<void> upsertUserProfile({
    required String uid,
    required String username,
    required String bio,
    String? email,
    String? avatarUrl,
  }) async {
    final userRef = _userDoc(uid);
    if (userRef == null) return;
    final existing = await userRef.get();
    final existingData = existing.data();
    final trimmedName = username.trim();
    final effectiveName = trimmedName.isNotEmpty
        ? trimmedName
        : (existingData?['username']?.toString() ?? 'Cinema Lover');
    final payload = <String, dynamic>{
      'uid': uid,
      'username': effectiveName,
      'bio': bio.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (avatarUrl != null && avatarUrl.isNotEmpty) 'avatar_url': avatarUrl,
      'updated_at': FieldValue.serverTimestamp(),
      if (!existing.exists) 'created_at': FieldValue.serverTimestamp(),
    };
    await userRef.set(payload, SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------------
  // Watchlist (`want_to_watch` and `watched` separate subcollections)
  // ---------------------------------------------------------------------------

  Future<void> setWatchlistStatus({
    required Movie movie,
    required String status,
    required DateTime dateAdded,
    double? personalRating,
  }) async {
    final userRef = _requireUserDoc();

    final docId = movie.tmdbId.toString();
    final targetSub = status == Movie.statusWatched
        ? _watchedSubcollection
        : _wantToWatchSubcollection;
    final otherSub = status == Movie.statusWatched
        ? _wantToWatchSubcollection
        : _watchedSubcollection;

    final db = _firestore!;
    final batch = db.batch();
    batch.set(
      userRef.collection(targetSub).doc(docId),
      {
        ..._moviePayload(movie),
        'status': status,
        'date_added': Timestamp.fromDate(dateAdded),
        'personal_rating': personalRating,
        'updated_at': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    batch.delete(userRef.collection(otherSub).doc(docId));
    await batch.commit();
  }

  Future<void> updateMovieEntry({
    required Movie movie,
    required String status,
    required DateTime dateAdded,
    double? personalRating,
  }) async {
    await setWatchlistStatus(
      movie: movie,
      status: status,
      dateAdded: dateAdded,
      personalRating: personalRating,
    );
    await syncMovieMetadataAcrossSubcollections(movie);
  }

  /// Propagates edited movie metadata (title, release year, overview, etc.)
  /// to matching `diary_entries` and `custom_*` collection docs in Firestore.
  Future<void> syncMovieMetadataAcrossSubcollections(Movie movie) async {
    final userRef = _userDoc(null);
    if (userRef == null) return;

    final diarySnap = await userRef
        .collection(_diarySubcollection)
        .where('tmdb_id', isEqualTo: movie.tmdbId)
        .get();
    for (final doc in diarySnap.docs) {
      await doc.reference.set({
        ..._moviePayload(movie),
        'movie_title': movie.title,
        'movie_poster_path': movie.posterPath,
        'movie_release_date': movie.releaseDate,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    final collectionsSnap =
        await userRef.collection(_collectionsSubcollection).get();
    final docId = movie.tmdbId.toString();
    for (final colDoc in collectionsSnap.docs) {
      final data = colDoc.data();
      if (_isMetaDoc(colDoc, data)) continue;
      final colId = (data['id'] as num?)?.toInt() ?? int.tryParse(colDoc.id);
      final name = (data['collection_name'] ?? 'collection').toString();
      final subName =
          data['subcollection_name']?.toString() ??
          subcollectionNameFor(
            MovieCollection(id: colId, name: name, createdAt: DateTime.now()),
          );
      final memberRef = userRef.collection(subName).doc(docId);
      final memberDoc = await memberRef.get();
      if (memberDoc.exists) {
        await memberRef.set(_moviePayload(movie), SetOptions(merge: true));
      }
    }
  }

  Future<void> updatePersonalRating({
    required Movie movie,
    required double rating,
    DateTime? dateAdded,
  }) async {
    final status = movie.watchlistStatus == Movie.statusWantToWatch
        ? Movie.statusWantToWatch
        : Movie.statusWatched;
    await setWatchlistStatus(
      movie: movie,
      status: status,
      dateAdded: dateAdded ?? movie.dateAdded ?? DateTime.now(),
      personalRating: rating,
    );
  }

  Future<void> removeFromWatchlist(int tmdbId) async {
    final userRef = _requireUserDoc();

    final docId = tmdbId.toString();
    final batch = _firestore!.batch();
    batch.delete(userRef.collection(_wantToWatchSubcollection).doc(docId));
    batch.delete(userRef.collection(_watchedSubcollection).doc(docId));
    await batch.commit();
  }

  // ---------------------------------------------------------------------------
  // Diary Entries (`users/{uid}/diary_entries/{entryId}`)
  // ---------------------------------------------------------------------------

  Future<void> upsertDiaryEntry({
    required DiaryEntry entry,
    Movie? movie,
  }) async {
    if (entry.id == null) {
      throw ArgumentError('Diary entry ID cannot be null.');
    }
    final userRef = _requireUserDoc();

    await userRef.collection(_diarySubcollection).doc(entry.id.toString()).set({
      'id': entry.id,
      'tmdb_id': entry.tmdbId,
      'movie_title': entry.movieTitle,
      'movie_poster_path': entry.moviePosterPath,
      'movie_release_date': entry.movieReleaseDate,
      if (movie != null) ..._moviePayload(movie),
      'watch_date': Timestamp.fromDate(entry.watchDate),
      'rating': entry.rating,
      'review': entry.review,
      'mood': entry.mood,
      'photo_paths': entry.photoPaths,
      'created_at': Timestamp.fromDate(entry.createdAt),
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteDiaryEntry(int entryId) async {
    final userRef = _requireUserDoc();
    await userRef
        .collection(_diarySubcollection)
        .doc(entryId.toString())
        .delete();
  }

  // ---------------------------------------------------------------------------
  // Custom Collections (`collections` index + dedicated `custom_*` subcollection)
  // ---------------------------------------------------------------------------

  Future<String> _resolveSubcollectionName(
    DocumentReference<Map<String, dynamic>> userRef,
    MovieCollection collection,
  ) async {
    final indexDoc = await userRef
        .collection(_collectionsSubcollection)
        .doc(collection.id.toString())
        .get();
    final existing = indexDoc.data()?['subcollection_name']?.toString();
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    return subcollectionNameFor(collection);
  }

  Future<void> upsertCollection(MovieCollection collection) async {
    if (collection.id == null) {
      throw ArgumentError('Collection ID cannot be null.');
    }
    final userRef = _requireUserDoc();

    final subName = await _resolveSubcollectionName(userRef, collection);
    final batch = _firestore!.batch();

    batch.set(
      userRef.collection(_collectionsSubcollection).doc(collection.id.toString()),
      {
        'id': collection.id,
        'collection_name': collection.name,
        'description': collection.description,
        'subcollection_name': subName,
        'created_at': Timestamp.fromDate(collection.createdAt),
        'updated_at': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    batch.set(
      userRef.collection(subName).doc(_collectionMetaDocId),
      {
        '_is_meta': true,
        'collection_id': collection.id,
        'collection_name': collection.name,
        'description': collection.description,
        'created_at': Timestamp.fromDate(collection.createdAt),
        'updated_at': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    await batch.commit();
  }

  Future<void> deleteCollection(MovieCollection collection) async {
    if (collection.id == null) {
      throw ArgumentError('Collection ID cannot be null.');
    }
    final userRef = _requireUserDoc();

    final indexDocRef =
        userRef.collection(_collectionsSubcollection).doc(collection.id.toString());
    final subName = await _resolveSubcollectionName(userRef, collection);

    await _deleteAllDocsInCollection(userRef.collection(subName));
    await indexDocRef.delete();
  }

  Future<void> _deleteAllDocsInCollection(
    CollectionReference<Map<String, dynamic>> colRef,
  ) async {
    final snap = await colRef.get();
    if (snap.docs.isEmpty) return;
    const chunkSize = 450;
    for (var i = 0; i < snap.docs.length; i += chunkSize) {
      final end = (i + chunkSize < snap.docs.length)
          ? i + chunkSize
          : snap.docs.length;
      final batch = _firestore!.batch();
      for (final doc in snap.docs.sublist(i, end)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  Future<void> addMovieToCollection({
    required MovieCollection collection,
    required Movie movie,
  }) async {
    if (collection.id == null) {
      throw ArgumentError('Collection ID cannot be null.');
    }
    final userRef = _requireUserDoc();

    final subName = await _resolveSubcollectionName(userRef, collection);
    final batch = _firestore!.batch();

    batch.set(
      userRef.collection(_collectionsSubcollection).doc(collection.id.toString()),
      {
        'id': collection.id,
        'collection_name': collection.name,
        'description': collection.description,
        'subcollection_name': subName,
        'created_at': Timestamp.fromDate(collection.createdAt),
        'updated_at': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    batch.set(
      userRef.collection(subName).doc(_collectionMetaDocId),
      {
        '_is_meta': true,
        'collection_id': collection.id,
        'collection_name': collection.name,
        'description': collection.description,
        'created_at': Timestamp.fromDate(collection.createdAt),
        'updated_at': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    batch.set(
      userRef.collection(subName).doc(movie.tmdbId.toString()),
      {
        ..._moviePayload(movie),
        'added_at': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    await batch.commit();
  }

  Future<void> removeMovieFromCollection({
    required MovieCollection collection,
    required int tmdbId,
  }) async {
    if (collection.id == null) {
      throw ArgumentError('Collection ID cannot be null.');
    }
    final userRef = _requireUserDoc();

    final indexRef =
        userRef.collection(_collectionsSubcollection).doc(collection.id.toString());
    final indexDoc = await indexRef.get();
    final subName =
        indexDoc.data()?['subcollection_name']?.toString() ??
        subcollectionNameFor(collection);

    final batch = _firestore!.batch();
    batch.delete(userRef.collection(subName).doc(tmdbId.toString()));
    if (indexDoc.exists) {
      batch.set(
        indexRef,
        {'updated_at': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  // ---------------------------------------------------------------------------
  // Full Hydrate / Push / Clear for Authenticated User
  // ---------------------------------------------------------------------------

  Future<FirestoreSnapshot?> fetchSnapshotFromFirestore({String? uid}) async {
    final userRef = _userDoc(uid);
    if (userRef == null) return null;

    final results = await Future.wait([
      userRef.collection(_wantToWatchSubcollection).get(),
      userRef.collection(_watchedSubcollection).get(),
      userRef.collection(_diarySubcollection).get(),
      userRef.collection(_collectionsSubcollection).get(),
    ]);
    final wantSnap = results[0];
    final watchedSnap = results[1];
    final diarySnap = results[2];
    final collectionsSnap = results[3];

    final customSnaps = <String, QuerySnapshot<Map<String, dynamic>>>{};
    final subNames = <String>[];
    for (final doc in collectionsSnap.docs) {
      final data = doc.data();
      if (_isMetaDoc(doc, data)) continue;
      final collectionId =
          (data['id'] as num?)?.toInt() ?? _stableCollectionIdFromDocId(doc.id);
      final name =
          (data['collection_name'] ?? 'Untitled Collection').toString();
      final subName =
          data['subcollection_name']?.toString() ??
          subcollectionNameFor(
            MovieCollection(
              id: collectionId,
              name: name,
              createdAt: DateTime.now(),
            ),
          );
      subNames.add(subName);
    }

    final subSnaps = await Future.wait(
      subNames.map((subName) => userRef.collection(subName).get()),
    );
    for (var i = 0; i < subNames.length; i++) {
      customSnaps[subNames[i]] = subSnaps[i];
    }

    return _snapshotFromQuerySnapshots(
      wantSnap: wantSnap,
      watchedSnap: watchedSnap,
      diarySnap: diarySnap,
      collectionsSnap: collectionsSnap,
      customSnaps: customSnaps,
    );
  }

  FirestoreSnapshot _snapshotFromQuerySnapshots({
    required QuerySnapshot<Map<String, dynamic>> wantSnap,
    required QuerySnapshot<Map<String, dynamic>> watchedSnap,
    required QuerySnapshot<Map<String, dynamic>> diarySnap,
    required QuerySnapshot<Map<String, dynamic>> collectionsSnap,
    required Map<String, QuerySnapshot<Map<String, dynamic>>> customSnaps,
  }) {
    final movieByTmdbId = <int, Movie>{};
    final watchlistRows = <FirestoreWatchlistRow>[];

    void ingestStatusDocs(
      QuerySnapshot<Map<String, dynamic>> snap,
      String status,
    ) {
      for (final doc in snap.docs) {
        final data = doc.data();
        if (_isMetaDoc(doc, data)) continue;
        final tmdbId =
            (data['tmdb_id'] as num?)?.toInt() ?? int.tryParse(doc.id);
        if (tmdbId == null) continue;
        final movie = _movieFromMap(data, fallbackTmdbId: tmdbId);
        movieByTmdbId[tmdbId] = movie;
        watchlistRows.add(
          FirestoreWatchlistRow(
            tmdbId: tmdbId,
            status: status,
            dateAdded: (_parseFirestoreDate(data['date_added']) ?? DateTime.now())
                .toIso8601String(),
            personalRating: (data['personal_rating'] as num?)?.toDouble(),
          ),
        );
      }
    }

    ingestStatusDocs(wantSnap, Movie.statusWantToWatch);
    ingestStatusDocs(watchedSnap, Movie.statusWatched);

    final diaryEntries = <DiaryEntry>[];
    for (final doc in diarySnap.docs) {
      final data = doc.data();
      if (_isMetaDoc(doc, data)) continue;
      final tmdbId = (data['tmdb_id'] as num?)?.toInt();
      if (tmdbId == null) continue;

      if (!movieByTmdbId.containsKey(tmdbId)) {
        movieByTmdbId[tmdbId] = _movieFromMap(data, fallbackTmdbId: tmdbId);
      }

      final rawPhotos = data['photo_paths'];
      final photos = rawPhotos is List
          ? rawPhotos.map((e) => e.toString()).toList()
          : const <String>[];

      diaryEntries.add(
        DiaryEntry(
          id: (data['id'] as num?)?.toInt() ?? int.tryParse(doc.id),
          movieId: 0,
          tmdbId: tmdbId,
          movieTitle:
              (data['movie_title'] ?? data['title'] ?? 'Untitled').toString(),
          moviePosterPath:
              (data['movie_poster_path'] ?? data['poster_path'])?.toString(),
          movieReleaseDate:
              (data['movie_release_date'] ?? data['release_date'] ?? '')
                  .toString(),
          watchDate: _parseFirestoreDate(data['watch_date']) ?? DateTime.now(),
          rating: (data['rating'] as num?)?.toDouble() ?? 3.0,
          review: (data['review'] ?? '').toString(),
          mood: (data['mood'] ?? '').toString(),
          photoPaths: photos,
          createdAt: _parseFirestoreDate(data['created_at']) ?? DateTime.now(),
        ),
      );
    }

    final collections = <MovieCollection>[];
    final collectionMovieTmdbIds = <int, List<int>>{};

    for (final doc in collectionsSnap.docs) {
      final data = doc.data();
      if (_isMetaDoc(doc, data)) continue;
      final collectionId =
          (data['id'] as num?)?.toInt() ?? _stableCollectionIdFromDocId(doc.id);

      final collection = MovieCollection(
        id: collectionId,
        name: (data['collection_name'] ?? 'Untitled Collection').toString(),
        description: (data['description'] ?? '').toString(),
        createdAt: _parseFirestoreDate(data['created_at']) ?? DateTime.now(),
      );
      collections.add(collection);
      final subName =
          data['subcollection_name']?.toString() ??
          subcollectionNameFor(collection);
      final subSnap = customSnaps[subName];
      final tmdbIds = <int>[];
      if (subSnap != null) {
        for (final mDoc in subSnap.docs) {
          final mData = mDoc.data();
          if (_isMetaDoc(mDoc, mData)) continue;
          final tmdbId =
              (mData['tmdb_id'] as num?)?.toInt() ?? int.tryParse(mDoc.id);
          if (tmdbId == null) continue;
          tmdbIds.add(tmdbId);
          if (!movieByTmdbId.containsKey(tmdbId)) {
            movieByTmdbId[tmdbId] = _movieFromMap(
              mData,
              fallbackTmdbId: tmdbId,
            );
          }
        }
      }
      collectionMovieTmdbIds[collectionId] = tmdbIds;
    }

    watchlistRows.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
    diaryEntries.sort((a, b) {
      final watchCmp = b.watchDate.compareTo(a.watchDate);
      if (watchCmp != 0) return watchCmp;
      return b.createdAt.compareTo(a.createdAt);
    });
    collections.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return FirestoreSnapshot(
      movies: movieByTmdbId.values.toList(),
      watchlistRows: watchlistRows,
      diaryEntries: diaryEntries,
      collections: collections,
      collectionMovieTmdbIds: collectionMovieTmdbIds,
    );
  }

  Future<void> pushAllLocalData({
    required List<Movie> watchlistMovies,
    required List<DiaryEntry> diaryEntries,
    required List<MovieCollection> collections,
    Map<int, Movie> moviesByTmdbId = const {},
    bool clearRemoteFirst = false,
  }) async {
    final userRef = _userDoc(null);
    if (userRef == null) return;

    if (clearRemoteFirst) {
      await clearAllRemoteData();
    }

    for (final movie in watchlistMovies) {
      final status = movie.watchlistStatus;
      if (status == null) continue;
      await setWatchlistStatus(
        movie: movie,
        status: status,
        dateAdded: movie.dateAdded ?? DateTime.now(),
        personalRating: movie.personalRating,
      );
    }

    for (final entry in diaryEntries) {
      await upsertDiaryEntry(
        entry: entry,
        movie: moviesByTmdbId[entry.tmdbId],
      );
    }

    for (final collection in collections) {
      await upsertCollection(collection);
      for (final movie in collection.movies) {
        await addMovieToCollection(collection: collection, movie: movie);
      }
    }
  }

  Future<void> clearAllRemoteData({String? uid}) async {
    final userRef = _userDoc(uid);
    if (userRef == null) return;

    final collectionsSnap =
        await userRef.collection(_collectionsSubcollection).get();
    for (final doc in collectionsSnap.docs) {
      final data = doc.data();
      if (_isMetaDoc(doc, data)) continue;
      final id = (data['id'] as num?)?.toInt() ?? int.tryParse(doc.id) ?? 0;
      final name = (data['collection_name'] ?? 'collection').toString();
      final subName =
          data['subcollection_name']?.toString() ??
          subcollectionNameFor(
            MovieCollection(id: id, name: name, createdAt: DateTime.now()),
          );
      await _deleteCollectionDocs(userRef.collection(subName));
    }

    await _deleteCollectionDocs(userRef.collection(_collectionsSubcollection));
    await _deleteCollectionDocs(userRef.collection(_diarySubcollection));
    await _deleteCollectionDocs(userRef.collection(_wantToWatchSubcollection));
    await _deleteCollectionDocs(userRef.collection(_watchedSubcollection));
  }

  Future<void> _deleteCollectionDocs(
    CollectionReference<Map<String, dynamic>> colRef,
  ) async {
    final snap = await colRef.get();
    if (snap.docs.isEmpty) return;
    final toDelete =
        snap.docs.where((doc) => !_isMetaDoc(doc, doc.data())).toList();
    const chunkSize = 450;
    for (var i = 0; i < toDelete.length; i += chunkSize) {
      final end = (i + chunkSize < toDelete.length)
          ? i + chunkSize
          : toDelete.length;
      final batch = _firestore!.batch();
      for (final doc in toDelete.sublist(i, end)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  Map<String, dynamic> _moviePayload(Movie movie) {
    return {
      'tmdb_id': movie.tmdbId,
      'title': movie.title,
      'poster_path': movie.posterPath,
      'backdrop_path': movie.backdropPath,
      'release_date': movie.releaseDate,
      'overview': movie.overview,
      'vote_average': movie.voteAverage,
      'runtime': movie.runtime,
      'genres': movie.genres,
      'director': movie.director,
      'cast_list': movie.cast,
    };
  }

  Movie _movieFromMap(
    Map<String, dynamic> data, {
    required int fallbackTmdbId,
  }) {
    List<String> parseStringList(dynamic raw) {
      if (raw is List) return raw.map((e) => e.toString()).toList();
      return const [];
    }

    return Movie(
      tmdbId: (data['tmdb_id'] as num?)?.toInt() ?? fallbackTmdbId,
      title: (data['movie_title'] ?? data['title'] ?? 'Untitled').toString(),
      posterPath:
          (data['poster_path'] ?? data['movie_poster_path'])?.toString(),
      backdropPath: data['backdrop_path']?.toString(),
      releaseDate:
          (data['release_date'] ?? data['movie_release_date'] ?? '').toString(),
      overview: (data['overview'] ?? '').toString(),
      voteAverage: (data['vote_average'] as num?)?.toDouble() ?? 0.0,
      runtime: (data['runtime'] as num?)?.toInt(),
      genres: parseStringList(data['genres']),
      director: data['director']?.toString(),
      cast: parseStringList(data['cast_list']),
    );
  }
}
