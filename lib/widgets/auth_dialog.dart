import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:movie_memoir/providers/profile_provider.dart';
import 'package:movie_memoir/services/auth_service.dart';
import 'package:movie_memoir/theme/app_theme.dart';
import 'package:movie_memoir/widgets/app_feedback.dart';
import 'package:provider/provider.dart';

/// Shared Firebase Authentication Sign-In / Registration dialog and guard.
class AuthPromptHelper {
  AuthPromptHelper._();

  static String friendlyFirestoreError(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'Firestore permission denied. Publish firestore.rules in Firebase Console.';
      case 'unavailable':
      case 'failed-precondition':
        return 'Cloud Firestore is not ready or unreachable. Check Firebase Console.';
      default:
        return e.message ?? 'Firestore sync failed. Please try again.';
    }
  }

  /// Ensures a user is signed in when Firebase Auth is active.
  /// Returns `true` if already signed in (or if Firebase is offline in unit tests),
  /// or opens the Sign In / Create Account dialog and returns whether auth succeeded.
  static Future<bool> ensureAuthenticated(
    BuildContext context, {
    bool initialRegisterMode = false,
  }) async {
    final profileProvider = context.read<ProfileProvider>();
    if (!profileProvider.isAuthAvailable || profileProvider.isSignedIn) {
      return true;
    }
    return showAuthDialog(
      context,
      initialRegisterMode: initialRegisterMode,
    );
  }

  static Future<bool> showAuthDialog(
    BuildContext context, {
    bool initialRegisterMode = false,
  }) async {
    final profileProvider = context.read<ProfileProvider>();
    final formKey = GlobalKey<FormState>();
    final usernameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    final confirmPasswordCtrl = TextEditingController();
    bool isRegisterMode = initialRegisterMode;
    bool obscurePassword = true;
    bool obscureConfirm = true;
    bool isSubmitting = false;
    String? errorMessage;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(isRegisterMode ? 'Create Account' : 'Sign In'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.elevatedSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: isSubmitting
                                  ? null
                                  : () => setDialogState(() {
                                        isRegisterMode = false;
                                        errorMessage = null;
                                      }),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: !isRegisterMode
                                      ? AppColors.gold
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  'Sign In',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: !isRegisterMode
                                        ? AppColors.obsidian
                                        : AppColors.slate,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: isSubmitting
                                  ? null
                                  : () => setDialogState(() {
                                        isRegisterMode = true;
                                        errorMessage = null;
                                      }),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: isRegisterMode
                                      ? AppColors.gold
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  'Create Account',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isRegisterMode
                                        ? AppColors.obsidian
                                        : AppColors.slate,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isRegisterMode
                          ? 'Create a MovieMemoir account to save and sync your profile, watchlist, diary, and collections.'
                          : 'Sign in with your MovieMemoir email and password.',
                      style: const TextStyle(
                        color: AppColors.slate,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (isRegisterMode) ...[
                      const RequiredFieldLabel('Username', isRequired: true),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: usernameCtrl,
                        enabled: !isSubmitting,
                        decoration: const InputDecoration(
                          hintText: 'Enter your display name',
                        ),
                        validator: (value) {
                          if (!isRegisterMode) return null;
                          if ((value ?? '').trim().isEmpty) {
                            return 'Username is required.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    const RequiredFieldLabel('Email', isRequired: true),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: emailCtrl,
                      enabled: !isSubmitting,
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
                    const SizedBox(height: 12),
                    const RequiredFieldLabel('Password', isRequired: true),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: passwordCtrl,
                      enabled: !isSubmitting,
                      obscureText: obscurePassword,
                      decoration: InputDecoration(
                        hintText: isRegisterMode
                            ? 'At least 6 characters'
                            : 'Enter your password',
                        suffixIcon: IconButton(
                          onPressed: isSubmitting
                              ? null
                              : () => setDialogState(
                                    () => obscurePassword = !obscurePassword,
                                  ),
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: AppColors.slate,
                          ),
                        ),
                      ),
                      validator: (value) {
                        final text = value ?? '';
                        if (text.isEmpty) {
                          return 'Password is required.';
                        }
                        if (isRegisterMode && text.length < 6) {
                          return 'Password must be at least 6 characters.';
                        }
                        return null;
                      },
                    ),
                    if (isRegisterMode) ...[
                      const SizedBox(height: 12),
                      const RequiredFieldLabel(
                        'Confirm Password',
                        isRequired: true,
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: confirmPasswordCtrl,
                        enabled: !isSubmitting,
                        obscureText: obscureConfirm,
                        decoration: InputDecoration(
                          hintText: 'Re-enter your password',
                          suffixIcon: IconButton(
                            onPressed: isSubmitting
                                ? null
                                : () => setDialogState(
                                      () => obscureConfirm = !obscureConfirm,
                                    ),
                            icon: Icon(
                              obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                              color: AppColors.slate,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (!isRegisterMode) return null;
                          if ((value ?? '').isEmpty) {
                            return 'Please confirm your password.';
                          }
                          if (value != passwordCtrl.text) {
                            return 'Passwords do not match.';
                          }
                          return null;
                        },
                      ),
                    ],
                    if (!isRegisterMode) ...[
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  final email = emailCtrl.text.trim();
                                  if (email.isEmpty || !email.contains('@')) {
                                    setDialogState(() {
                                      errorMessage =
                                          'Enter your email above to reset your password.';
                                    });
                                    return;
                                  }
                                  setDialogState(() {
                                    isSubmitting = true;
                                    errorMessage = null;
                                  });
                                  try {
                                    await profileProvider
                                        .sendPasswordResetEmail(email);
                                    if (dialogCtx.mounted) {
                                      setDialogState(() => isSubmitting = false);
                                      AppFeedback.showSuccess(
                                        context,
                                        'Password reset email sent to $email.',
                                      );
                                    }
                                  } on AuthException catch (e) {
                                    if (dialogCtx.mounted) {
                                      setDialogState(() {
                                        isSubmitting = false;
                                        errorMessage = e.message;
                                      });
                                    }
                                  }
                                },
                          child: const Text(
                            'Forgot password?',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                    if (errorMessage != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.crimson.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.crimson.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          errorMessage!,
                          style: const TextStyle(
                            color: AppColors.crimson,
                            fontSize: 12,
                          ),
                        ),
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
                    : () => Navigator.of(dialogCtx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setDialogState(() {
                          isSubmitting = true;
                          errorMessage = null;
                        });
                        try {
                          if (isRegisterMode) {
                            await profileProvider.registerWithEmailPassword(
                              email: emailCtrl.text,
                              password: passwordCtrl.text,
                              username: usernameCtrl.text,
                            );
                          } else {
                            await profileProvider.signInWithEmailPassword(
                              email: emailCtrl.text,
                              password: passwordCtrl.text,
                            );
                          }
                          if (dialogCtx.mounted) {
                            Navigator.of(dialogCtx).pop(true);
                          }
                          if (context.mounted) {
                            AppFeedback.showSuccess(
                              context,
                              isRegisterMode
                                  ? 'Account created successfully!'
                                  : 'Signed in successfully!',
                            );
                          }
                        } on AuthException catch (e) {
                          if (dialogCtx.mounted) {
                            setDialogState(() {
                              isSubmitting = false;
                              errorMessage = e.message;
                            });
                          }
                        } on FirebaseException catch (e, st) {
                          debugPrint(
                            'Firestore sync failed during auth: $e\n$st',
                          );
                          if (dialogCtx.mounted) {
                            setDialogState(() {
                              isSubmitting = false;
                              errorMessage = friendlyFirestoreError(e);
                            });
                          }
                        } catch (e, st) {
                          debugPrint('Auth failed: $e\n$st');
                          if (dialogCtx.mounted) {
                            setDialogState(() {
                              isSubmitting = false;
                              errorMessage =
                                  'Authentication failed. Please try again.';
                            });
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
                    : Text(isRegisterMode ? 'Register' : 'Sign In'),
              ),
            ],
          );
        },
      ),
    );
    return result == true;
  }
}
