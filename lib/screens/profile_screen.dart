import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movie_memoir/models/movie_collection.dart';
import 'package:movie_memoir/providers/diary_provider.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/providers/profile_provider.dart';
import 'package:movie_memoir/screens/movie_details_screen.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/movie_poster_image.dart';
import 'package:provider/provider.dart';

/// User profile with viewing statistics, custom movie collections, and settings.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profileProvider = context.watch<ProfileProvider>();
    final movieProvider = context.watch<MovieProvider>();
    final diaryProvider = context.watch<DiaryProvider>();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Profile',
                    style: Theme.of(context).textTheme.displayMedium,
                  ),
                  IconButton(
                    tooltip: 'Edit Profile',
                    onPressed: () => _showEditProfileDialog(context),
                    icon: const Icon(Icons.edit_outlined, color: AppColors.gold),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // User Identity Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => _pickAvatar(context),
                      child: Stack(
                        children: [
                          Container(
                            width: 74,
                            height: 74,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.gold,
                                width: 2,
                              ),
                              color: AppColors.elevatedSurface,
                            ),
                            child: ClipOval(
                              child: profileProvider.avatarPath != null
                                  ? LocalPhotoImage(
                                      path: profileProvider.avatarPath!,
                                      width: 74,
                                      height: 74,
                                      borderRadius: 37,
                                    )
                                  : Center(
                                      child: Text(
                                        profileProvider.username.isNotEmpty
                                            ? profileProvider.username[0]
                                                .toUpperCase()
                                            : 'M',
                                        style: const TextStyle(
                                          color: AppColors.goldBright,
                                          fontSize: 28,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: const BoxDecoration(
                                color: AppColors.gold,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                size: 13,
                                color: AppColors.obsidian,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profileProvider.username,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            profileProvider.bio,
                            style: const TextStyle(
                              color: AppColors.slate,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),
              Text(
                'Your Cinema Stats',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.9,
                children: [
                  _ProfileStatCard(
                    label: 'Movies Watched',
                    value: '${movieProvider.watchedCount}',
                    icon: Icons.check_circle_outline_rounded,
                    color: AppColors.emerald,
                  ),
                  _ProfileStatCard(
                    label: 'In Watchlist',
                    value: '${movieProvider.wantToWatchCount}',
                    icon: Icons.bookmark_outline_rounded,
                    color: AppColors.gold,
                  ),
                  _ProfileStatCard(
                    label: 'Diary Entries',
                    value: '${diaryProvider.totalEntries}',
                    icon: Icons.auto_stories_outlined,
                    color: AppColors.amber,
                  ),
                  _ProfileStatCard(
                    label: 'Average Rating',
                    value: diaryProvider.averageRating > 0
                        ? '${diaryProvider.averageRating.toStringAsFixed(1)} ★'
                        : '—',
                    icon: Icons.star_outline_rounded,
                    color: AppColors.goldBright,
                  ),
                ],
              ),

              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Custom Collections',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _showCreateCollectionDialog(context),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('New Collection'),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (movieProvider.collections.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Curate personal shelves',
                        style: TextStyle(
                          color: AppColors.ivory,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tap a starter theme below or create your own collection:',
                        style: TextStyle(color: AppColors.slate, fontSize: 12.5),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: MovieCollection.starterSuggestions.map((item) {
                          return ActionChip(
                            avatar: const Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: AppColors.gold,
                            ),
                            label: Text(item['name']!),
                            onPressed: () {
                              movieProvider.createCollection(
                                item['name']!,
                                item['description']!,
                              );
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                )
              else
                ...movieProvider.collections.map(
                  (col) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _CollectionCard(
                      collection: col,
                      onTap: () => _openCollectionDetailSheet(context, col),
                    ),
                  ),
                ),

              const SizedBox(height: 26),
              Text(
                'Settings',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Material(
                color: AppColors.cardSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.key_rounded,
                        color: AppColors.gold,
                      ),
                      title: const Text(
                        'TMDB API Key',
                        style: TextStyle(
                          color: AppColors.ivory,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        movieProvider.hasApiKey
                            ? 'Live TMDB connection active'
                            : 'Not set (using curated offline catalog)',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.slate,
                      ),
                      onTap: () => showTmdbApiKeyDialog(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.person_outline_rounded,
                        color: AppColors.slate,
                      ),
                      title: const Text(
                        'Edit Username & Bio',
                        style: TextStyle(
                          color: AppColors.ivory,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.slate,
                      ),
                      onTap: () => _showEditProfileDialog(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.delete_sweep_outlined,
                        color: AppColors.crimson,
                      ),
                      title: const Text(
                        'Reset Local Library & Diary',
                        style: TextStyle(
                          color: AppColors.crimson,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Removes all watchlist items, diary entries, and collections',
                        style: TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                      onTap: () => _confirmResetData(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Center(
                child: Text(
                  'MovieMemoir · Private Cinema Journal',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAvatar(BuildContext context) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (picked != null && context.mounted) {
        String resolvedPath = picked.path;
        if (kIsWeb) {
          final bytes = await picked.readAsBytes();
          resolvedPath = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        }
        if (!context.mounted) return;
        await context.read<ProfileProvider>().updateProfile(
              avatarPath: resolvedPath,
            );
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open photo gallery.')),
      );
    }
  }

  Future<void> _showEditProfileDialog(BuildContext context) async {
    final profileProvider = context.read<ProfileProvider>();
    final nameCtrl = TextEditingController(text: profileProvider.username);
    final bioCtrl = TextEditingController(text: profileProvider.bio);

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Username'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bioCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Short Biography'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
      await profileProvider.updateProfile(
        username: nameCtrl.text,
        bio: bioCtrl.text,
      );
    }
  }

  Future<void> _showCreateCollectionDialog(
    BuildContext context, {
    MovieCollection? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(existing == null ? 'New Collection' : 'Edit Collection'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Collection Name',
                  hintText: 'e.g., Comfort Movies',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Why these films belong together',
                ),
              ),
              if (existing == null) ...[
                const SizedBox(height: 14),
                const Text(
                  'Quick ideas:',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: MovieCollection.starterSuggestions.map((s) {
                    return ActionChip(
                      label: Text(
                        s['name']!,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      onPressed: () {
                        nameCtrl.text = s['name']!;
                        descCtrl.text = s['description']!;
                      },
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(existing == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    );

    if (confirmed == true &&
        nameCtrl.text.trim().isNotEmpty &&
        context.mounted) {
      final provider = context.read<MovieProvider>();
      if (existing?.id != null) {
        await provider.updateCollection(
          existing!.id!,
          nameCtrl.text,
          descCtrl.text,
        );
      } else {
        await provider.createCollection(nameCtrl.text, descCtrl.text);
      }
    }
  }

  Future<void> _openCollectionDetailSheet(
    BuildContext context,
    MovieCollection collection,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Consumer<MovieProvider>(
          builder: (context, provider, _) {
            final current = provider.collections.firstWhere(
              (c) => c.id == collection.id,
              orElse: () => collection,
            );
            final allAvailable = [
              ...provider.watchlistMovies,
              ...provider.trendingMovies,
            ];
            final seen = <int>{};
            final candidates =
                allAvailable.where((m) => seen.add(m.tmdbId)).toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.72,
              maxChildSize: 0.92,
              builder: (_, controller) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  current.name,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                if (current.description.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    current.description,
                                    style: const TextStyle(
                                      color: AppColors.slate,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit Collection',
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: AppColors.slate,
                            ),
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              _showCreateCollectionDialog(
                                context,
                                existing: current,
                              );
                            },
                          ),
                          IconButton(
                            tooltip: 'Delete Collection',
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.crimson,
                            ),
                            onPressed: () async {
                              if (current.id != null) {
                                await provider.deleteCollection(current.id!);
                              }
                              if (sheetCtx.mounted) {
                                Navigator.of(sheetCtx).pop();
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView(
                          controller: controller,
                          children: [
                            if (current.movies.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 18),
                                child: Text(
                                  'No movies in this collection yet. Toggle films below to add them.',
                                  style: TextStyle(color: AppColors.muted),
                                ),
                              )
                            else ...[
                              const Text(
                                'In this collection',
                                style: TextStyle(
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...current.movies.map(
                                (m) => ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: MoviePosterImage(
                                    imageUrl: m.posterUrl,
                                    title: m.title,
                                    width: 40,
                                    height: 58,
                                    borderRadius: 6,
                                  ),
                                  title: Text(
                                    m.title,
                                    style: const TextStyle(
                                      color: AppColors.ivory,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    m.releaseYear,
                                    style:
                                        const TextStyle(color: AppColors.muted),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(
                                      Icons.remove_circle_outline_rounded,
                                      color: AppColors.crimson,
                                    ),
                                    onPressed: () =>
                                        provider.toggleMovieInCollection(
                                      current.id!,
                                      m,
                                    ),
                                  ),
                                  onTap: () {
                                    Navigator.of(sheetCtx).pop();
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            MovieDetailsScreen(movie: m),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                            const Divider(height: 28),
                            const Text(
                              'Add from your library & trending',
                              style: TextStyle(
                                color: AppColors.slate,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...candidates.map((m) {
                              final inCol = provider.isMovieInCollection(
                                current.id!,
                                m.tmdbId,
                              );
                              return CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: inCol,
                                activeColor: AppColors.gold,
                                checkColor: AppColors.obsidian,
                                secondary: MoviePosterImage(
                                  imageUrl: m.posterUrl,
                                  title: m.title,
                                  width: 36,
                                  height: 52,
                                  borderRadius: 6,
                                ),
                                title: Text(
                                  m.title,
                                  style: const TextStyle(
                                    color: AppColors.ivory,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Text(
                                  m.releaseYear,
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                                onChanged: (_) =>
                                    provider.toggleMovieInCollection(
                                  current.id!,
                                  m,
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _confirmResetData(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Reset Local Data?'),
        content: const Text(
          'This will permanently clear your watchlist, watched movies, diary entries, and custom collections.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.crimson,
              foregroundColor: AppColors.ivory,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Reset All'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<MovieProvider>().clearAllUserData();
      if (!context.mounted) return;
      context.read<DiaryProvider>().clearLocalCache();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Local library and diary cleared.')),
      );
    }
  }
}

/// Reusable dialog to configure and validate a user's TMDB API key.
Future<void> showTmdbApiKeyDialog(BuildContext context) async {
  final profileProvider = context.read<ProfileProvider>();
  final movieProvider = context.read<MovieProvider>();
  final controller = TextEditingController(text: profileProvider.tmdbApiKey);
  bool isValidating = false;
  String? errorText;

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('TMDB API Key'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Paste your TMDB API v3 key (or v4 Read Access Token) from themoviedb.org/settings/api to enable live movie search and full catalog discovery.',
                  style: TextStyle(color: AppColors.slate, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    labelText: 'API Key / Token',
                    hintText: 'Leave empty for built-in catalog',
                    errorText: errorText,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: isValidating
                    ? null
                    : () => Navigator.of(dialogCtx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isValidating
                    ? null
                    : () async {
                        setDialogState(() {
                          isValidating = true;
                          errorText = null;
                        });
                        final ok = await movieProvider.updateApiKey(
                          controller.text,
                        );
                        if (!dialogCtx.mounted) return;
                        if (ok) {
                          await profileProvider.refreshApiKeyFromPrefs();
                          if (dialogCtx.mounted) {
                            Navigator.of(dialogCtx).pop();
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  controller.text.trim().isEmpty
                                      ? 'Switched to built-in curated catalog.'
                                      : 'TMDB API key verified and saved!',
                                ),
                              ),
                            );
                          }
                        } else {
                          setDialogState(() {
                            isValidating = false;
                            errorText =
                                'Could not verify key with TMDB. Check key or internet.';
                          });
                        }
                      },
                child: isValidating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.obsidian,
                        ),
                      )
                    : const Text('Save'),
              ),
            ],
          );
        },
      );
    },
  );
}

class _ProfileStatCard extends StatelessWidget {
  const _ProfileStatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({
    required this.collection,
    required this.onTap,
  });

  final MovieCollection collection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final previewMovies = collection.movies.take(3).toList();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 72,
              height: 62,
              child: previewMovies.isEmpty
                  ? Container(
                      decoration: BoxDecoration(
                        color: AppColors.elevatedSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Icon(
                        Icons.movie_filter_outlined,
                        color: AppColors.gold,
                      ),
                    )
                  : Stack(
                      children: List.generate(previewMovies.length, (i) {
                        return Positioned(
                          left: i * 14.0,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.obsidian),
                            ),
                            child: MoviePosterImage(
                              imageUrl: previewMovies[i].posterUrl,
                              title: previewMovies[i].title,
                              width: 42,
                              height: 62,
                              borderRadius: 7,
                            ),
                          ),
                        );
                      }),
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    collection.name,
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                    ),
                  ),
                  if (collection.description.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      collection.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.slate,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Text(
                    '${collection.movies.length} ${collection.movies.length == 1 ? 'movie' : 'movies'}',
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.slate),
          ],
        ),
      ),
    );
  }
}
