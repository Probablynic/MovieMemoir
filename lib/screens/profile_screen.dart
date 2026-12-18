import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:movie_memoir/models/movie_collection.dart';
import 'package:movie_memoir/providers/diary_provider.dart';
import 'package:movie_memoir/providers/movie_provider.dart';
import 'package:movie_memoir/providers/profile_provider.dart';
import 'package:movie_memoir/screens/movie_details_screen.dart';
import 'package:movie_memoir/services/auth_service.dart';
import 'package:movie_memoir/services/storage_service.dart';
import 'package:movie_memoir/services/file_export_stub.dart'
    if (dart.library.js_interop) 'package:movie_memoir/services/file_export_web.dart'
    if (dart.library.io) 'package:movie_memoir/services/file_export_io.dart';
import 'package:movie_memoir/services/pdf_export_service.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/app_feedback.dart';
import 'package:movie_memoir/widgets/auth_dialog.dart';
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
                          if (profileProvider.isAuthAvailable) ...[
                            const SizedBox(height: 8),
                            GestureDetector(
                              onTap: profileProvider.isSignedIn
                                  ? null
                                  : () => AuthPromptHelper.showAuthDialog(
                                        context,
                                      ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    profileProvider.isSignedIn
                                        ? Icons.cloud_done_outlined
                                        : Icons.login_rounded,
                                    size: 13,
                                    color: profileProvider.isSignedIn
                                        ? AppColors.emerald
                                        : AppColors.gold,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      profileProvider.isSignedIn
                                          ? (profileProvider.email ?? 'Synced')
                                          : 'Not signed in · Tap to Sign In / Register',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: profileProvider.isSignedIn
                                            ? AppColors.emerald
                                            : AppColors.gold,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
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
                children: [
                  Expanded(
                    child: Text(
                      'Custom Collections',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: 10),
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
                            onPressed: () async {
                              final authenticated =
                                  await AuthPromptHelper.ensureAuthenticated(
                                context,
                              );
                              if (!authenticated || !context.mounted) return;
                              try {
                                await movieProvider.createCollection(
                                  item['name']!,
                                  item['description']!,
                                );
                                if (!context.mounted) return;
                                AppFeedback.showSuccess(
                                  context,
                                  'Collection created successfully!',
                                );
                              } on FirebaseException catch (e, st) {
                                debugPrint(
                                  'Starter collection Firestore error: $e\n$st',
                                );
                                if (!context.mounted) return;
                                AppFeedback.showError(
                                  context,
                                  AuthPromptHelper.friendlyFirestoreError(e),
                                );
                              } catch (e, st) {
                                debugPrint(
                                  'Starter collection create failed: $e\n$st',
                                );
                                if (!context.mounted) return;
                                AppFeedback.showError(
                                  context,
                                  'Something went wrong. Please try again.',
                                );
                              }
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
                        Icons.picture_as_pdf_rounded,
                        color: AppColors.gold,
                      ),
                      title: const Text(
                        'Export Data',
                        style: TextStyle(
                          color: AppColors.ivory,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Export your library & diary to PDF or backup JSON',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.slate,
                      ),
                      onTap: () => _showExportDataDialog(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.restore_rounded,
                        color: AppColors.emerald,
                      ),
                      title: const Text(
                        'Restore Data',
                        style: TextStyle(
                          color: AppColors.ivory,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Recover from a saved snapshot or backup JSON',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.slate,
                      ),
                      onTap: () => _showRestoreDataDialog(context),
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
                    if (profileProvider.isAuthAvailable) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          profileProvider.isSignedIn
                              ? Icons.logout_rounded
                              : Icons.person_add_alt_1_rounded,
                          color: profileProvider.isSignedIn
                              ? AppColors.amber
                              : AppColors.gold,
                        ),
                        title: Text(
                          profileProvider.isSignedIn
                              ? 'Sign Out'
                              : 'Sign In / Register',
                          style: const TextStyle(
                            color: AppColors.ivory,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          profileProvider.isSignedIn
                              ? (profileProvider.email ??
                                  'Signed in · Syncing to Firebase')
                              : 'Sign in or create an account to save your profile',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.slate,
                        ),
                        onTap: profileProvider.isSignedIn
                            ? () => _confirmSignOut(context)
                            : () => AuthPromptHelper.showAuthDialog(context),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Center(
                child: Column(
                  children: [
                    Text(
                      'MovieMemoir · Private Cinema Journal',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.slate,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'The Movie Database (TMDB)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'This product uses the TMDB API but is not endorsed or certified by TMDB.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                    SizedBox(height: 10),
                    Text(
                      '© 2026 MovieMemoir. All rights reserved.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 11),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Designed & built by Niecos Apostol',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAvatar(BuildContext context) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;

    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        imageQuality: 75,
      );
      if (picked == null || !context.mounted) return;
      final resolvedPath = await AppFeedback.validateAndResolvePickedImage(picked);
      final bytes = await picked.readAsBytes();
      if (!context.mounted) return;
      AppFeedback.showInfo(context, 'Uploading profile photo...');
      await context.read<ProfileProvider>().uploadAvatarBytes(
            bytes,
            fallbackLocalPath: resolvedPath,
          );
      if (!context.mounted) return;
      AppFeedback.showSuccess(context, 'Photo uploaded successfully!');
    } on StorageUploadException catch (e) {
      if (!context.mounted) return;
      AppFeedback.showError(context, e.message);
    } on FirebaseException catch (e, st) {
      debugPrint('Avatar Firestore update failed: $e\n$st');
      if (!context.mounted) return;
      AppFeedback.showError(
        context,
        AuthPromptHelper.friendlyFirestoreError(e),
      );
    } catch (e, st) {
      debugPrint('Avatar upload failed: $e\n$st');
      if (!context.mounted) return;
      AppFeedback.showError(
        context,
        'Photo upload failed. Please check the image and try again.',
      );
    }
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Sign Out?'),
        content: const Text(
          'Your profile, watchlist, diary entries, and collections remain safely saved in Firebase for when you sign back in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<ProfileProvider>().signOut();
      if (!context.mounted) return;
      AppFeedback.showSuccess(context, 'Signed out successfully.');
    } catch (e, st) {
      debugPrint('Sign out failed: $e\n$st');
      if (!context.mounted) return;
      AppFeedback.showError(context, 'Unable to sign out. Please try again.');
    }
  }

  Future<String?> _promptReauthPassword(
    BuildContext context, {
    required String newEmail,
  }) async {
    final formKey = GlobalKey<FormState>();
    final passwordCtrl = TextEditingController();
    bool obscure = true;

    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Verify Password'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Enter your current password to verify updating your email to $newEmail.',
                    style: const TextStyle(
                      color: AppColors.slate,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const RequiredFieldLabel(
                    'Current Password',
                    isRequired: true,
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: passwordCtrl,
                    obscureText: obscure,
                    decoration: InputDecoration(
                      hintText: 'Enter current password',
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setDialogState(() => obscure = !obscure),
                        icon: Icon(
                          obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                          color: AppColors.slate,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if ((value ?? '').isEmpty) {
                        return 'Current password is required.';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  Navigator.of(dialogCtx).pop(passwordCtrl.text);
                },
                child: const Text('Verify & Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showEditProfileDialog(BuildContext context) async {
    final profileProvider = context.read<ProfileProvider>();
    final authenticated = await AuthPromptHelper.ensureAuthenticated(
      context,
      initialRegisterMode: true,
    );
    if (!authenticated || !context.mounted) return;

    if (profileProvider.isSignedIn) {
      try {
        await profileProvider.refreshProfileFromFirestore();
      } on FirebaseException catch (e, st) {
        debugPrint('Profile refresh from Firestore failed: $e\n$st');
        if (context.mounted) {
          AppFeedback.showError(
            context,
            AuthPromptHelper.friendlyFirestoreError(e),
          );
        }
      } catch (e, st) {
        debugPrint('Profile refresh failed: $e\n$st');
      }
      if (!context.mounted) return;
    }

    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: profileProvider.username);
    final initialEmail = (profileProvider.email ?? '').trim();
    final emailCtrl = TextEditingController(text: initialEmail);
    final bioCtrl = TextEditingController(text: profileProvider.bio);
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Edit Profile'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const RequiredFieldLabel('Username', isRequired: true),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: nameCtrl,
                      enabled: !isSaving,
                      decoration: const InputDecoration(
                        hintText: 'Enter your display name',
                      ),
                      validator: (value) {
                        if ((value ?? '').trim().isEmpty) {
                          return 'Username is required.';
                        }
                        return null;
                      },
                    ),
                    if (profileProvider.isSignedIn) ...[
                      const SizedBox(height: 12),
                      const RequiredFieldLabel('Email', isRequired: true),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: emailCtrl,
                        enabled: !isSaving,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          hintText: 'you@example.com',
                        ),
                        validator: (value) {
                          final trimmed = (value ?? '').trim();
                          if (trimmed.isEmpty) {
                            return 'Email is required.';
                          }
                          final emailRegex = RegExp(
                            r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                          );
                          if (!emailRegex.hasMatch(trimmed)) {
                            return 'Please enter a valid email address.';
                          }
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    const RequiredFieldLabel(
                      'Short Biography',
                      isRequired: false,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: bioCtrl,
                      enabled: !isSaving,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Share a short note about your film taste',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed:
                    isSaving ? null : () => Navigator.of(dialogCtx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        final nextEmail = emailCtrl.text.trim();
                        final emailChanged = profileProvider.isSignedIn &&
                            nextEmail.isNotEmpty &&
                            nextEmail.toLowerCase() !=
                                initialEmail.toLowerCase();

                        String? reauthPassword;
                        if (emailChanged) {
                          reauthPassword = await _promptReauthPassword(
                            dialogCtx,
                            newEmail: nextEmail,
                          );
                          if (reauthPassword == null || !dialogCtx.mounted) {
                            return;
                          }
                        }

                        setDialogState(() => isSaving = true);
                        try {
                          if (emailChanged && reauthPassword != null) {
                            await profileProvider.updateEmailWithReauth(
                              newEmail: nextEmail,
                              currentPassword: reauthPassword,
                            );
                          }
                          await profileProvider.updateProfile(
                            username: nameCtrl.text,
                            bio: bioCtrl.text,
                          );
                          if (dialogCtx.mounted) {
                            Navigator.of(dialogCtx).pop();
                          }
                          if (context.mounted) {
                            AppFeedback.showSuccess(
                              context,
                              emailChanged
                                  ? 'Profile updated! Check your inbox to verify your new email.'
                                  : 'Profile updated successfully!',
                            );
                          }
                        } on AuthException catch (e) {
                          if (dialogCtx.mounted) {
                            setDialogState(() => isSaving = false);
                          }
                          if (context.mounted) {
                            AppFeedback.showError(context, e.message);
                          }
                        } on FirebaseException catch (e, st) {
                          debugPrint('Firestore profile update failed: $e\n$st');
                          if (dialogCtx.mounted) {
                            setDialogState(() => isSaving = false);
                          }
                          if (context.mounted) {
                            AppFeedback.showError(
                              context,
                              AuthPromptHelper.friendlyFirestoreError(e),
                            );
                          }
                        } catch (e, st) {
                          debugPrint('Profile update failed: $e\n$st');
                          if (dialogCtx.mounted) {
                            setDialogState(() => isSaving = false);
                          }
                          if (context.mounted) {
                            AppFeedback.showError(
                              context,
                              'Something went wrong. Please try again.',
                            );
                          }
                        }
                      },
                child: isSaving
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
      ),
    );
  }

  Future<void> _showCreateCollectionDialog(
    BuildContext context, {
    MovieCollection? existing,
  }) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    final isEditing = existing != null;
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final provider = context.read<MovieProvider>();
    bool isSubmitting = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(isEditing ? 'Edit Collection' : 'New Collection'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const RequiredFieldLabel(
                      'Collection Name',
                      isRequired: true,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: nameCtrl,
                      enabled: !isSubmitting,
                      decoration: const InputDecoration(
                        hintText: 'e.g., Comfort Movies',
                      ),
                      validator: (value) {
                        final trimmed = (value ?? '').trim();
                        if (trimmed.isEmpty) {
                          return 'Collection name is required.';
                        }
                        if (provider.hasDuplicateCollection(
                          trimmed,
                          excludeId: existing?.id,
                        )) {
                          return 'A collection with this name already exists.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    const RequiredFieldLabel(
                      'Description',
                      isRequired: false,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: descCtrl,
                      enabled: !isSubmitting,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Why these films belong together',
                      ),
                    ),
                    if (!isEditing) ...[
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
                            onPressed: isSubmitting
                                ? null
                                : () {
                                    nameCtrl.text = s['name']!;
                                    descCtrl.text = s['description']!;
                                    formKey.currentState?.validate();
                                  },
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting
                    ? null
                    : () => Navigator.of(dialogCtx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setDialogState(() => isSubmitting = true);
                        try {
                          if (isEditing && existing.id != null) {
                            await provider.updateCollection(
                              existing.id!,
                              nameCtrl.text,
                              descCtrl.text,
                            );
                          } else {
                            await provider.createCollection(
                              nameCtrl.text,
                              descCtrl.text,
                            );
                          }
                          if (dialogCtx.mounted) {
                            Navigator.of(dialogCtx).pop();
                          }
                          if (context.mounted) {
                            AppFeedback.showSuccess(
                              context,
                              isEditing
                                  ? 'Collection updated successfully!'
                                  : 'Collection created successfully!',
                            );
                          }
                        } on FirebaseException catch (e, st) {
                          debugPrint('Firestore collection save failed: $e\n$st');
                          if (dialogCtx.mounted) {
                            setDialogState(() => isSubmitting = false);
                          }
                          if (context.mounted) {
                            AppFeedback.showError(
                              context,
                              AuthPromptHelper.friendlyFirestoreError(e),
                            );
                          }
                        } catch (e, st) {
                          debugPrint('Collection save failed: $e\n$st');
                          if (dialogCtx.mounted) {
                            setDialogState(() => isSubmitting = false);
                          }
                          if (context.mounted) {
                            AppFeedback.showError(
                              context,
                              'Something went wrong. Please try again.',
                            );
                          }
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.obsidian,
                        ),
                      )
                    : Text(isEditing ? 'Save' : 'Create'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openCollectionDetailSheet(
    BuildContext context,
    MovieCollection collection,
  ) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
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
                              if (current.id == null) return;
                              final confirmed = await AppFeedback.confirmDelete(
                                context,
                                title: 'Delete Collection?',
                                message:
                                    'Are you sure you want to delete "${current.name}"? This action cannot be undone.',
                                confirmLabel: 'Delete',
                              );
                              if (!confirmed || !context.mounted) return;
                              try {
                                await provider.deleteCollection(current.id!);
                                if (sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop();
                                }
                                if (context.mounted) {
                                  AppFeedback.showSuccess(
                                    context,
                                    'Collection deleted successfully!',
                                  );
                                }
                              } on FirebaseException catch (e, st) {
                                debugPrint(
                                  'Firestore delete collection failed: $e\n$st',
                                );
                                if (context.mounted) {
                                  AppFeedback.showError(
                                    context,
                                    AuthPromptHelper.friendlyFirestoreError(e),
                                  );
                                }
                              } catch (e, st) {
                                debugPrint('Delete collection failed: $e\n$st');
                                if (context.mounted) {
                                  AppFeedback.showError(
                                    context,
                                    'Something went wrong. Please try again.',
                                  );
                                }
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
                                    onPressed: () async {
                                      final confirmed =
                                          await AppFeedback.confirmDelete(
                                        context,
                                        title: 'Remove from Collection?',
                                        message:
                                            'Remove "${m.title}" from "${current.name}"?',
                                        confirmLabel: 'Remove',
                                      );
                                      if (!confirmed || !context.mounted) return;
                                      try {
                                        await provider.toggleMovieInCollection(
                                          current.id!,
                                          m,
                                        );
                                        if (!context.mounted) return;
                                        AppFeedback.showSuccess(
                                          context,
                                          'Removed "${m.title}" from collection.',
                                        );
                                      } on FirebaseException catch (e, st) {
                                        debugPrint(
                                          'Firestore remove from collection failed: $e\n$st',
                                        );
                                        if (!context.mounted) return;
                                        AppFeedback.showError(
                                          context,
                                          AuthPromptHelper.friendlyFirestoreError(
                                            e,
                                          ),
                                        );
                                      } catch (e, st) {
                                        debugPrint(
                                          'Remove from collection failed: $e\n$st',
                                        );
                                        if (!context.mounted) return;
                                        AppFeedback.showError(
                                          context,
                                          'Something went wrong. Please try again.',
                                        );
                                      }
                                    },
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
                                onChanged: (_) async {
                                  try {
                                    await provider.toggleMovieInCollection(
                                      current.id!,
                                      m,
                                    );
                                  } on FirebaseException catch (e, st) {
                                    debugPrint(
                                      'Firestore toggle movie in collection failed: $e\n$st',
                                    );
                                    if (!context.mounted) return;
                                    AppFeedback.showError(
                                      context,
                                      AuthPromptHelper.friendlyFirestoreError(e),
                                    );
                                  } catch (e, st) {
                                    debugPrint(
                                      'Toggle movie in collection failed: $e\n$st',
                                    );
                                    if (!context.mounted) return;
                                    AppFeedback.showError(
                                      context,
                                      'Something went wrong. Please try again.',
                                    );
                                  }
                                },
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

  Future<void> _showExportDataDialog(BuildContext context) async {
    final movieProvider = context.read<MovieProvider>();
    final diaryProvider = context.read<DiaryProvider>();
    final profileProvider = context.read<ProfileProvider>();
    bool isExporting = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Export Data'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Export your MovieMemoir watchlist, watched films, diary reflections, ratings, and custom collections.',
                    style: TextStyle(color: AppColors.slate, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: isExporting
                          ? null
                          : () async {
                              setDialogState(() => isExporting = true);
                              try {
                                final savedLocation =
                                    await PdfExportService.exportReportPdf(
                                  username: profileProvider.username,
                                  bio: profileProvider.bio,
                                  watchlistMovies:
                                      movieProvider.watchlistMovies,
                                  diaryEntries: diaryProvider.entries,
                                  collections: movieProvider.collections,
                                );
                                if (dialogCtx.mounted) {
                                  Navigator.of(dialogCtx).pop();
                                }
                                if (context.mounted) {
                                  AppFeedback.showSuccess(
                                    context,
                                    'PDF exported successfully! ($savedLocation)',
                                  );
                                }
                              } catch (e, st) {
                                debugPrint('PDF export failed: $e\n$st');
                                if (dialogCtx.mounted) {
                                  setDialogState(() => isExporting = false);
                                }
                                if (context.mounted) {
                                  AppFeedback.showError(
                                    context,
                                    'Failed to export PDF. Please try again.',
                                  );
                                }
                              }
                            },
                      icon: isExporting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.obsidian,
                              ),
                            )
                          : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: Text(
                        isExporting ? 'Generating PDF...' : 'Export as PDF',
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: isExporting
                          ? null
                          : () async {
                              setDialogState(() => isExporting = true);
                              try {
                                await movieProvider.saveBackupSnapshot(
                                  username: profileProvider.username,
                                  bio: profileProvider.bio,
                                  avatarPath: profileProvider.avatarPath,
                                );
                                final jsonStr =
                                    await movieProvider.exportBackupJson(
                                  username: profileProvider.username,
                                  bio: profileProvider.bio,
                                  avatarPath: profileProvider.avatarPath,
                                );
                                final stamp = DateFormat('yyyyMMdd_HHmm')
                                    .format(DateTime.now());
                                await saveExportedFile(
                                  filename: 'MovieMemoir_Backup_$stamp.json',
                                  bytes: Uint8List.fromList(utf8.encode(jsonStr)),
                                  mimeType: 'application/json',
                                );
                                await Clipboard.setData(
                                  ClipboardData(text: jsonStr),
                                );
                                if (dialogCtx.mounted) {
                                  Navigator.of(dialogCtx).pop();
                                }
                                if (context.mounted) {
                                  AppFeedback.showSuccess(
                                    context,
                                    'Backup saved & copied to clipboard!',
                                  );
                                }
                              } catch (e, st) {
                                debugPrint('Backup export failed: $e\n$st');
                                if (dialogCtx.mounted) {
                                  setDialogState(() => isExporting = false);
                                }
                                if (context.mounted) {
                                  AppFeedback.showError(
                                    context,
                                    'Failed to export backup. Please try again.',
                                  );
                                }
                              }
                            },
                      icon: const Icon(Icons.save_alt_rounded, size: 18),
                      label: const Text('Save & Copy JSON Backup'),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isExporting
                      ? null
                      : () => Navigator.of(dialogCtx).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showRestoreDataDialog(BuildContext context) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    final movieProvider = context.read<MovieProvider>();
    final diaryProvider = context.read<DiaryProvider>();
    final profileProvider = context.read<ProfileProvider>();
    final snapshot = await movieProvider.getBackupSnapshotSummary();
    if (!context.mounted) return;

    final formKey = GlobalKey<FormState>();
    final jsonController = TextEditingController();
    bool isRestoring = false;

    Future<void> performRestore(
      String rawJson,
      StateSetter setDialogState,
      BuildContext dialogCtx,
    ) async {
      final confirmed = await AppFeedback.confirmDelete(
        context,
        title: 'Restore Data?',
        message:
            'Restoring will replace your current watchlist, diary entries, and collections with the selected backup.',
        confirmLabel: 'Restore',
      );
      if (!confirmed || !dialogCtx.mounted) return;

      setDialogState(() => isRestoring = true);
      try {
        final restoredProfile =
            await movieProvider.restoreFromBackupJson(rawJson);
        await diaryProvider.loadEntries();
        if (restoredProfile != null) {
          await profileProvider.updateProfile(
            username: restoredProfile['username']?.toString(),
            bio: restoredProfile['bio']?.toString(),
            avatarPath: restoredProfile['avatar_path']?.toString(),
          );
        }
        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
        if (context.mounted) {
          AppFeedback.showSuccess(context, 'Data restored successfully!');
        }
      } catch (e, st) {
        debugPrint('Restore data failed: $e\n$st');
        if (dialogCtx.mounted) setDialogState(() => isRestoring = false);
        if (context.mounted) {
          AppFeedback.showError(
            context,
            'Invalid backup data. Please check and try again.',
          );
        }
      }
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final savedAtRaw = snapshot?['exported_at']?.toString();
            final savedAt =
                savedAtRaw != null ? DateTime.tryParse(savedAtRaw) : null;
            return AlertDialog(
              title: const Text('Restore Data'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (snapshot != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.elevatedSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.emerald.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Last Local Backup Snapshot',
                              style: TextStyle(
                                color: AppColors.ivory,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              savedAt != null
                                  ? DateFormat('MMM d, yyyy · h:mm a')
                                      .format(savedAt)
                                  : 'Saved snapshot',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${snapshot['watchlist_count']} movies · ${snapshot['diary_count']} diary · ${snapshot['collections_count']} collections',
                              style: const TextStyle(
                                color: AppColors.emerald,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: isRestoring
                                    ? null
                                    : () => performRestore(
                                          snapshot['raw'].toString(),
                                          setDialogState,
                                          dialogCtx,
                                        ),
                                icon: const Icon(Icons.restore_rounded, size: 17),
                                label: const Text('Restore Snapshot'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ] else
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          'No local snapshot saved yet. You can paste a MovieMemoir JSON backup below.',
                          style: TextStyle(color: AppColors.slate, fontSize: 12.5),
                        ),
                      ),
                    Form(
                      key: formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const RequiredFieldLabel(
                            'Backup JSON',
                            isRequired: true,
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: jsonController,
                            enabled: !isRestoring,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              hintText: 'Paste exported MovieMemoir JSON backup...',
                            ),
                            validator: (value) {
                              final trimmed = (value ?? '').trim();
                              if (trimmed.isEmpty) {
                                return 'Backup JSON is required.';
                              }
                              try {
                                final decoded = jsonDecode(trimmed);
                                if (decoded is! Map ||
                                    decoded['movies'] is! List ||
                                    decoded['watchlist'] is! List) {
                                  return 'Invalid MovieMemoir backup format.';
                                }
                              } catch (_) {
                                return 'Enter valid JSON backup text.';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isRestoring
                      ? null
                      : () => Navigator.of(dialogCtx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isRestoring
                      ? null
                      : () {
                          if (!formKey.currentState!.validate()) return;
                          performRestore(
                            jsonController.text,
                            setDialogState,
                            dialogCtx,
                          );
                        },
                  child: isRestoring
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.obsidian,
                          ),
                        )
                      : const Text('Restore JSON'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmResetData(BuildContext context) async {
    final authenticated = await AuthPromptHelper.ensureAuthenticated(context);
    if (!authenticated || !context.mounted) return;
    final confirmed = await AppFeedback.confirmDelete(
      context,
      title: 'Reset Local Data?',
      message:
          'This will clear your watchlist, watched movies, diary entries, and custom collections. A local snapshot will be saved so you can restore later.',
      confirmLabel: 'Reset All',
    );
    if (!confirmed || !context.mounted) return;
    try {
      final movieProvider = context.read<MovieProvider>();
      final profileProvider = context.read<ProfileProvider>();
      await movieProvider.saveBackupSnapshot(
        username: profileProvider.username,
        bio: profileProvider.bio,
        avatarPath: profileProvider.avatarPath,
      );
      await movieProvider.clearAllUserData();
      if (!context.mounted) return;
      context.read<DiaryProvider>().clearLocalCache();
      AppFeedback.showSuccess(context, 'Local library and diary cleared.');
    } catch (e, st) {
      debugPrint('Reset local data failed: $e\n$st');
      if (!context.mounted) return;
      AppFeedback.showError(context, 'Something went wrong. Please try again.');
    }
  }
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
