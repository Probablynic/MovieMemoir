import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Centralized color palette for MovieMemoir's dark cinematic aesthetic.
class AppColors {
  AppColors._();

  static const Color obsidian = Color(0xFF0A0A0F);
  static const Color charcoal = Color(0xFF13131B);
  static const Color cardSurface = Color(0xFF1A1A25);
  static const Color elevatedSurface = Color(0xFF232332);
  static const Color border = Color(0xFF2C2C3E);

  static const Color gold = Color(0xFFE5A93C);
  static const Color goldBright = Color(0xFFF6C667);
  static const Color amber = Color(0xFFD97736);
  static const Color goldGlow = Color(0x28E5A93C);

  static const Color ivory = Color(0xFFF4F1EA);
  static const Color slate = Color(0xFFA6A4B3);
  static const Color muted = Color(0xFF6E6D7D);

  static const Color emerald = Color(0xFF3FB984);
  static const Color crimson = Color(0xFFE05A6D);
  static const Color sky = Color(0xFF5CA4E6);
}

/// Configures Material 3 theming with editorial serif titles and crisp UI sans.
class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme => buildTheme();

  static ThemeData buildTheme({bool useGoogleFonts = true}) {
    final baseText = useGoogleFonts
        ? GoogleFonts.plusJakartaSansTextTheme(ThemeData.dark().textTheme)
        : ThemeData.dark().textTheme;

    TextStyle? displayFont({
      required double fontSize,
      required FontWeight fontWeight,
      double? letterSpacing,
      double? height,
    }) {
      if (useGoogleFonts) {
        return GoogleFonts.cormorantGaramond(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: AppColors.ivory,
          letterSpacing: letterSpacing,
          height: height,
        );
      }
      return TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: AppColors.ivory,
        letterSpacing: letterSpacing,
        height: height,
      );
    }

    final colorScheme = const ColorScheme.dark(
      primary: AppColors.gold,
      onPrimary: AppColors.obsidian,
      secondary: AppColors.amber,
      onSecondary: AppColors.obsidian,
      surface: AppColors.charcoal,
      onSurface: AppColors.ivory,
      surfaceContainerHighest: AppColors.elevatedSurface,
      error: AppColors.crimson,
      onError: AppColors.ivory,
      outline: AppColors.border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.obsidian,
      canvasColor: AppColors.charcoal,
      textTheme: baseText.copyWith(
        displayLarge: displayFont(
          fontSize: 34,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          height: 1.1,
        ),
        displayMedium: displayFont(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          height: 1.15,
        ),
        headlineMedium: displayFont(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
        titleLarge: baseText.titleLarge?.copyWith(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: AppColors.ivory,
          letterSpacing: -0.2,
        ),
        titleMedium: baseText.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppColors.ivory,
        ),
        bodyLarge: baseText.bodyLarge?.copyWith(
          fontSize: 15,
          color: AppColors.ivory,
          height: 1.5,
        ),
        bodyMedium: baseText.bodyMedium?.copyWith(
          fontSize: 13.5,
          color: AppColors.slate,
          height: 1.45,
        ),
        labelLarge: baseText.labelLarge?.copyWith(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: AppColors.ivory,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.obsidian,
        foregroundColor: AppColors.ivory,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: displayFont(
          fontSize: 26,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.cardSurface,
        hintStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
        labelStyle: const TextStyle(color: AppColors.slate, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.gold, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.crimson),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.obsidian,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ivory,
          side: const BorderSide(color: AppColors.border),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.cardSurface,
        selectedColor: AppColors.gold,
        labelStyle: const TextStyle(color: AppColors.slate, fontSize: 12.5),
        secondaryLabelStyle: const TextStyle(
          color: AppColors.obsidian,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.charcoal,
        modalBackgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.elevatedSurface,
        contentTextStyle: const TextStyle(color: AppColors.ivory),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
      ),
    );
  }
}
