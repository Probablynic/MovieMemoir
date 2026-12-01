import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_memoir/main.dart';
import 'package:movie_memoir/models/diary_entry.dart';
import 'package:movie_memoir/models/movie.dart';
import 'package:movie_memoir/services/database_service.dart';
import 'package:movie_memoir/services/movie_api_service.dart';
import 'package:movie_memoir/services/preferences_service.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('DatabaseService persistence', () {
    test('stores watchlist, diary entries, and custom collections', () async {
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

      await dbService.setWatchlistStatus(movie, Movie.statusWatched);
      list = await dbService.getWatchlistMovies();
      expect(list.first.watchlistStatus, Movie.statusWatched);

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
      expect(entries.first.photoPaths, ['/tmp/ticket.jpg']);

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
  });

  group('MovieMemoirApp navigation and screens', () {
    testWidgets('renders 5 bottom navigation tabs and switches screens', (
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

      // Verify all 5 navigation items appear.
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Discover'), findsOneWidget);
      expect(find.text('My List'), findsOneWidget);
      expect(find.text('My Diary'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);

      // Home greeting & featured movie visible.
      expect(find.textContaining('Welcome back'), findsOneWidget);

      // Navigate to Discover tab.
      await tester.tap(find.text('Discover'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        find.text('Search movies, directors, genres...'),
        findsOneWidget,
      );

      // Navigate to My List tab (empty state).
      await tester.tap(find.text('My List'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('No saved movies yet'), findsOneWidget);

      // Navigate to My Diary tab (empty state).
      await tester.tap(find.text('My Diary'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Your movie diary is empty'), findsOneWidget);

      // Navigate to Profile tab.
      await tester.tap(find.text('Profile'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Your Cinema Stats'), findsOneWidget);
      expect(find.text('Custom Collections'), findsOneWidget);

      // Unmount widget tree before closing database.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await dbService.close();
      });
    });
  });
}
