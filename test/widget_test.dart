import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movie_memoir/main.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/services/database_service.dart';
import 'package:movie_memoir/services/movie_api_service.dart';
import 'package:movie_memoir/services/pdf_export_service.dart';
import 'package:movie_memoir/services/preferences_service.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/app_feedback.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  setUp(() {
    SharedPreferences.setMockInitialValues({'mm_tmdb_disconnected': true});
  });

  group('DatabaseService & validation integrity', () {
    test('stores watchlist, movie edits, diary entries, and collections', () async {
      final dbService = DatabaseService(
        databaseFactoryOverride: databaseFactoryFfi,
        databasePathOverride: inMemoryDatabasePath,
      );

      const movie = Movie(
        tmdbId: 157336,
        title: 'Interstellar',
        releaseDate: '2014-11-05',
        overview: 'Explorers travel through a wormhole.',
        voteAverage: 8.4,
        genres: ['Sci-Fi', 'Drama'],
      );

      await dbService.setWatchlistStatus(movie, Movie.statusWantToWatch);
      var list = await dbService.getWatchlistMovies();
      expect(list.length, 1);
      expect(list.first.watchlistStatus, Movie.statusWantToWatch);

      await dbService.updateMovieEntry(
        movie.copyWith(title: 'Interstellar (IMAX)', overview: 'Updated note'),
        status: Movie.statusWatched,
        personalRating: 5.0,
      );
      list = await dbService.getWatchlistMovies();
      expect(list.first.title, 'Interstellar (IMAX)');
      expect(list.first.watchlistStatus, Movie.statusWatched);
      expect(list.first.personalRating, 5.0);

      // Reject invalid empty movie title and out-of-range rating.
      await expectLater(
        () => dbService.upsertMovie(const Movie(tmdbId: -1, title: '   ')),
        throwsArgumentError,
      );
      await expectLater(
        () => dbService.updatePersonalRating(movie, 6.0),
        throwsArgumentError,
      );

      final entry = await dbService.insertDiaryEntry(
        movie,
        DiaryEntry(
          movieId: 0,
          tmdbId: movie.tmdbId,
          movieTitle: movie.title,
          watchDate: DateTime(2026, 11, 15),
          rating: 5.0,
          review: 'Unforgettable score and cinematography.',
          mood: 'mind_blown',
          photoPaths: const ['/tmp/ticket.jpg'],
          createdAt: DateTime(2026, 11, 15),
        ),
      );
      expect(entry.id, isNotNull);

      var entries = await dbService.getDiaryEntries();
      expect(entries.length, 1);
      expect(entries.first.rating, 5.0);

      await dbService.updateDiaryEntry(
        entries.first.copyWith(rating: 4.5, review: 'Even better on rewatch.'),
      );
      entries = await dbService.getDiaryEntries();
      expect(entries.first.rating, 4.5);
      expect(entries.first.review, 'Even better on rewatch.');

      final collection = await dbService.createCollection(
        'Comfort Movies',
        'Films to revisit anytime',
      );
      await dbService.addMovieToCollection(collection.id!, movie);
      var collections = await dbService.getCollections();
      expect(collections.length, 1);
      expect(collections.first.movies.length, 1);

      await dbService.removeMovieFromCollection(collection.id!, movie.tmdbId);
      collections = await dbService.getCollections();
      expect(collections.first.movies, isEmpty);

      await dbService.deleteDiaryEntry(entries.first.id!);
      expect(await dbService.getDiaryEntries(), isEmpty);

      await dbService.close();
    });

    test('validates uploaded photos and rejects empty or unsupported files', () async {
      final validPng = XFile.fromData(
        Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
        name: 'ticket.png',
      );
      final resolved = await AppFeedback.validateAndResolvePickedImage(validPng);
      expect(resolved, isNotEmpty);

      final emptyFile = XFile.fromData(Uint8List(0), name: 'empty.jpg');
      await expectLater(
        () => AppFeedback.validateAndResolvePickedImage(emptyFile),
        throwsFormatException,
      );

      final badFormat = XFile.fromData(
        Uint8List.fromList([1, 2, 3, 4, 5]),
        name: 'notes.txt',
      );
      await expectLater(
        () => AppFeedback.validateAndResolvePickedImage(badFormat),
        throwsFormatException,
      );
    });

    test('connects TMDB account-details and paginated search', () async {
      final mockClient = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/3/authentication/token/new')) {
          return http.Response(
            jsonEncode({'success': true, 'request_token': 'req_tok_123'}),
            200,
          );
        }
        if (path.endsWith('/3/authentication/token/validate_with_login')) {
          return http.Response(
            jsonEncode({'success': true, 'request_token': 'req_tok_123'}),
            200,
          );
        }
        if (path.endsWith('/3/authentication/session/new')) {
          return http.Response(
            jsonEncode({'success': true, 'session_id': 'sess_456'}),
            200,
          );
        }
        if (path.endsWith('/3/account')) {
          expect(request.url.queryParameters['session_id'], 'sess_456');
          return http.Response(
            jsonEncode({
              'id': 548,
              'username': 'travisbell',
              'name': 'Travis Bell',
              'iso_639_1': 'en',
              'iso_3166_1': 'CA',
              'include_adult': false,
              'avatar': {
                'tmdb': {'avatar_path': '/avatar.png'},
              },
            }),
            200,
          );
        }
        if (path.endsWith('/3/genre/movie/list')) {
          return http.Response(
            jsonEncode({
              'genres': [
                {'id': 18, 'name': 'Drama'},
              ],
            }),
            200,
          );
        }
        if (path.endsWith('/3/search/movie')) {
          return http.Response(
            jsonEncode({
              'page': 1,
              'total_pages': 3,
              'total_results': 52,
              'results': [
                {
                  'id': 27205,
                  'title': 'Inception',
                  'release_date': '2010-07-15',
                  'vote_average': 8.4,
                  'genre_ids': [18],
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final api = MovieApiService(client: mockClient, apiKey: 'test_v3_key');
      final account = await api.signInWithTmdbCredentials(
        username: 'travisbell',
        password: 'secret',
      );
      expect(account.id, 548);
      expect(account.username, 'travisbell');
      expect(account.sessionId, 'sess_456');

      final paged = await api.searchMoviesPaged('Inception');
      expect(paged.movies.length, 1);
      expect(paged.movies.first.title, 'Inception');
      expect(paged.totalPages, 3);
      expect(paged.totalResults, 52);
    });

    test('exports PDF bytes and restores SQLite backup round-trip', () async {
      final dbService = DatabaseService(
        databaseFactoryOverride: databaseFactoryFfi,
        databasePathOverride: inMemoryDatabasePath,
      );

      const movie = Movie(
        tmdbId: 129,
        title: 'Spirited Away',
        releaseDate: '2001-07-20',
      );
      await dbService.setWatchlistStatus(movie, Movie.statusWatched);
      await dbService.insertDiaryEntry(
        movie,
        DiaryEntry(
          movieId: 0,
          tmdbId: movie.tmdbId,
          movieTitle: movie.title,
          watchDate: DateTime(2026, 12, 1),
          rating: 5.0,
          review: 'Timeless animation.',
          mood: 'nostalgic',
          createdAt: DateTime(2026, 12, 1),
        ),
      );

      final watchlist = await dbService.getWatchlistMovies();
      final diary = await dbService.getDiaryEntries();
      final collections = await dbService.getCollections();

      final pdfBytes = PdfExportService.generateReportPdfBytes(
        username: 'Niecos',
        bio: 'Film journal',
        watchlistMovies: watchlist,
        diaryEntries: diary,
        collections: collections,
      );
      final pdfText = latin1.decode(pdfBytes);
      expect(pdfText.startsWith('%PDF-1.4'), isTrue);
      expect(pdfText.contains('%%EOF'), isTrue);
      expect(pdfText.contains('Spirited Away'), isTrue);
      expect(pdfText.contains('Niecos Apostol'), isTrue);

      final backup = await dbService.exportBackupMap();
      await dbService.clearAllUserData();
      expect(await dbService.getWatchlistMovies(), isEmpty);
      expect(await dbService.getDiaryEntries(), isEmpty);

      await dbService.restoreBackupMap(backup);
      expect((await dbService.getWatchlistMovies()).length, 1);
      expect((await dbService.getDiaryEntries()).length, 1);

      await dbService.close();
    });
  });

  group('MovieMemoirApp validation, dialogs, and notifications', () {
    testWidgets('validates forms, confirms deletes, and updates state', (
      WidgetTester tester,
    ) async {
      final dbService = DatabaseService(
        databaseFactoryOverride: databaseFactoryFfi,
        databasePathOverride: inMemoryDatabasePath,
      );

      await tester.runAsync(() async {
        await dbService.database;
      });

      await tester.pumpWidget(
        MovieMemoirApp(
          databaseService: dbService,
          apiService: MovieApiService(),
          preferencesService: PreferencesService(),
          theme: AppTheme.buildTheme(useGoogleFonts: false),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Navigate to My List and open Add Watched Movie form.
      await tester.tap(find.text('My List'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('Add Movie'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Watched Movie Manually'));
      await tester.pumpAndSettle();

      // Required field indicator '*' is shown.
      expect(find.text(' *'), findsWidgets);

      // Attempt submit without required Movie Title.
      await tester.tap(find.text('Save Movie'));
      await tester.pump();
      expect(find.text('Movie title is required.'), findsOneWidget);

      // Fill valid movie title and save.
      await tester.enterText(
        find.byType(TextFormField).first,
        'Past Lives',
      );
      await tester.pump();
      expect(find.text('Movie title is required.'), findsNothing);

      await tester.tap(find.text('Save Movie'));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();

      expect(find.text('Movie entry added successfully!'), findsOneWidget);
      expect(find.text('Past Lives'), findsOneWidget);

      // Open Delete confirmation dialog and cancel first.
      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Movie'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Movie?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Past Lives'), findsOneWidget);

      // Delete and confirm.
      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Movie'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.text('Movie entry deleted successfully!'), findsOneWidget);
      expect(find.text('No saved movies yet'), findsOneWidget);

      // Navigate to My Diary and verify required validation when saving without movie.
      await tester.tap(find.text('My Diary'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('Add Diary Entry').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Diary Entry'));
      await tester.pump();
      expect(find.text('Please select a movie before saving.'), findsOneWidget);

      // Navigate back and inspect Profile Settings + footer attribution.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Export Data'), findsOneWidget);
      expect(find.text('Restore Data'), findsOneWidget);
      expect(find.text('Reset Local Library & Diary'), findsOneWidget);
      expect(find.text('TMDB Account & Live Search'), findsNothing);
      expect(find.text('Edit Username & Bio'), findsNothing);
      expect(find.text('Designed & built by Niecos Apostol'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await dbService.close();
      });
    });
  });
}
