import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:movie_memoir/firebase_options.dart';
import 'package:movie_memoir/providers/diary_provider.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/providers/profile_provider.dart';
import 'package:movie_memoir/screens/discover_screen.dart';
import 'package:movie_memoir/screens/home_screen.dart';
import 'package:movie_memoir/screens/my_diary_screen.dart';
import 'package:movie_memoir/screens/my_list_screen.dart';
import 'package:movie_memoir/screens/profile_screen.dart';
import 'package:movie_memoir/services/database_service.dart';
import 'package:movie_memoir/services/movie_api_service.dart';
import 'package:movie_memoir/services/preferences_service.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/bottom_navigation.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(MovieMemoirApp());
}

/// Root widget configuring dependency injection, theme, and state providers.
class MovieMemoirApp extends StatelessWidget {
  MovieMemoirApp({
    super.key,
    DatabaseService? databaseService,
    MovieApiService? apiService,
    PreferencesService? preferencesService,
    ThemeData? theme,
  })  : _databaseService = databaseService ?? DatabaseService(),
        _apiService = apiService ?? MovieApiService(),
        _preferencesService = preferencesService ?? PreferencesService(),
        _theme = theme;

  final DatabaseService _databaseService;
  final MovieApiService _apiService;
  final PreferencesService _preferencesService;
  final ThemeData? _theme;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => MovieProvider(
            databaseService: _databaseService,
            apiService: _apiService,
            preferencesService: _preferencesService,
          )..initialize(),
        ),
        ChangeNotifierProvider(
          create: (_) => DiaryProvider(
            databaseService: _databaseService,
          )..loadEntries(),
        ),
        ChangeNotifierProvider(
          create: (ctx) {
            final movieProvider = ctx.read<MovieProvider>();
            final diaryProvider = ctx.read<DiaryProvider>();
            late final ProfileProvider profileProvider;
            profileProvider = ProfileProvider(
              preferencesService: _preferencesService,
              onAuthUserActive: (uid) async {
                await _databaseService.syncOnAuthChanged(uid);
                _databaseService.startRealtimeSync(uid, () {
                  movieProvider.refreshLibrary();
                  diaryProvider.loadEntries(showLoading: false);
                });
                await Future.wait([
                  movieProvider.refreshLibrary(),
                  diaryProvider.loadEntries(showLoading: false),
                ]);
              },
              onAuthSignedOut: () async {
                await _databaseService.clearLocalSessionOnSignOut();
                movieProvider.clearLocalCache();
                diaryProvider.clearLocalCache();
              },
            );
            return profileProvider..loadProfile();
          },
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'MovieMemoir',
        theme: _theme ?? AppTheme.darkTheme,
        builder: (context, child) {
          if (child == null) return const SizedBox.shrink();
          return LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth <= 480) return child;
              const double mobileWidth = 412;
              final double mobileHeight = constraints.maxHeight > 900
                  ? 860
                  : (constraints.maxHeight > 740
                      ? constraints.maxHeight - 32
                      : constraints.maxHeight);
              final mediaQuery = MediaQuery.of(context);
              return ColoredBox(
                color: const Color(0xFF050508),
                child: Center(
                  child: Container(
                    width: mobileWidth,
                    height: mobileHeight,
                    decoration: BoxDecoration(
                      color: AppColors.obsidian,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppColors.border, width: 1.5),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x99000000),
                          blurRadius: 36,
                          offset: Offset(0, 16),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(27),
                      child: MediaQuery(
                        data: mediaQuery.copyWith(
                          size: Size(mobileWidth, mobileHeight),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
        home: const MainShell(),
      ),
    );
  }
}

/// Persistent 5-tab navigation shell preserving state across all main screens.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  void _selectTab(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(onNavigateToTab: _selectTab),
      const DiscoverScreen(),
      MyListScreen(onGoToDiscover: () => _selectTab(1)),
      const MyDiaryScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: screens,
      ),
      bottomNavigationBar: MovieMemoirBottomNav(
        currentIndex: _selectedIndex,
        onTabSelected: _selectTab,
      ),
    );
  }
}
