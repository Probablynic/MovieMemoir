<p align="center">
  <img src="assets/images/app_icon.jpg" alt="MovieMemoir Icon" width="120"/>
</p>

# MovieMemoir

**MovieMemoir** is a personal cinematic movie diary and library application built with Flutter. Designed with a dark theater-inspired interface and warm gold accents, it lets film lovers discover movies via TMDB, organize their watchlist and watched history, preserve personal diary memories with mood tags and photos, and curate custom collections.

---

## Features

- **Personalized Home Dashboard**: Featured film banner, viewing statistics, trending & recommended carousels, watchlist preview, recently watched films, and recent diary memories
- **Discover & TMDB Integration**: Live movie search, trending/popular/upcoming/recommended carousels, genre filtering, and release year filtering (plus an offline curated catalog fallback)
- **Rich Movie Details**: High-resolution backdrops & posters, runtime, genres, synopsis, director & cast credits, TMDB & personal ratings, and similar movie recommendations
- **My List Library**: Filter between `All`, `Want to Watch`, and `Watched`, update viewing statuses, set personal ratings, and remove items
- **My Diary Journal**: Log watch dates, 1–5 star personal ratings, mood tags (`Inspired`, `Cozy`, `Thrilled`, `Nostalgic`, `Heartbroken`, `Mind-Blown`, `Amused`, `Reflective`), written reflections, and gallery photo memories with full edit & delete support
- **Profile & Custom Collections**: Personal profile with gallery avatar, cinema statistics, custom movie collections (e.g., *Comfort Movies*, *Childhood Favorites*, *Sad Romance*, *Favorite Horror Movies*, *Movies Worth Rewatching*), and TMDB API key settings

---

## Architecture

```text
lib/
  main.dart
  theme/
    app_theme.dart
  models/
    movie.dart
    diary_entry.dart
    movie_collection.dart
  services/
    movie_api_service.dart
    database_service.dart
    preferences_service.dart
  providers/
    movie_provider.dart
    diary_provider.dart
    profile_provider.dart
  screens/
    home_screen.dart
    discover_screen.dart
    movie_details_screen.dart
    my_list_screen.dart
    my_diary_screen.dart
    add_diary_screen.dart
    profile_screen.dart
  widgets/
    bottom_navigation.dart
    empty_state_widget.dart
    mood_selector.dart
    movie_card.dart
    movie_carousel.dart
    movie_poster_image.dart
    rating_widget.dart
```

---

## Getting Started

### Prerequisites

- Flutter SDK 3.x
- Dart SDK 3.x
- Android Studio or VS Code
- Optional: Free TMDB API key from [themoviedb.org](https://www.themoviedb.org/settings/api) (can also be entered directly inside **Profile → Settings → TMDB API Key**)

### Installation

```bash
flutter pub get
flutter run
```

To pass a TMDB API key at launch:

```bash
flutter run --dart-define=TMDB_API_KEY=your_tmdb_api_key
```
