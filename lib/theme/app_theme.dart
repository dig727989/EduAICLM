import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';

/// Tema global Dark UI de EduAICLM.
class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme {
    const baseTextTheme = TextTheme(
      headlineSmall: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        height: 1.45,
      ),
      bodyMedium: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.4,
      ),
      bodySmall: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      labelLarge: TextStyle(
        color: AppColors.onNeonMint,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.scaffoldBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primaryCyan,
        secondary: AppColors.neonMint,
        surface: AppColors.cardSurface,
        onPrimary: AppColors.textPrimary,
        onSecondary: AppColors.onNeonMint,
        onSurface: AppColors.textPrimary,
      ),
      textTheme: baseTextTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.scaffoldBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          side: const BorderSide(color: AppColors.cardBorder, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.listDivider,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.sunkenSurface,
        hintStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppColors.pillRadius),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppColors.pillRadius),
          borderSide: const BorderSide(color: AppColors.cardBorder, width: 0.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppColors.pillRadius),
          borderSide: const BorderSide(color: AppColors.primaryCyan, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.neonMint,
          foregroundColor: AppColors.onNeonMint,
          elevation: 0,
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppColors.pillRadius),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.cardSurface,
        contentTextStyle: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          side: const BorderSide(color: AppColors.neonMint, width: 1),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Decoración estándar para tarjetas elevadas (#1E222B con borde #2A2F3D, radio 16).
  static BoxDecoration elevatedCardDecoration({
    bool highlightNeon = false,
    double radius = AppColors.cardRadius,
  }) {
    return BoxDecoration(
      color: AppColors.cardSurface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: highlightNeon
            ? AppColors.neonMint.withValues(alpha: 0.55)
            : AppColors.cardBorder,
        width: 1,
      ),
    );
  }

  /// Decoración para contenedores hundidos tipo píldora (#0D0F12, radio 24).
  static BoxDecoration sunkenPillDecoration({
    double radius = AppColors.pillRadius,
    bool showSubtleBorder = true,
  }) {
    return BoxDecoration(
      color: AppColors.sunkenSurface,
      borderRadius: BorderRadius.circular(radius),
      border: showSubtleBorder
          ? Border.all(color: AppColors.cardBorder.withValues(alpha: 0.7), width: 1)
          : null,
    );
  }
}
