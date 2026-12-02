import 'package:flutter/material.dart';

/// CastiGrain palette, balanced with the 60-30-10 rule:
/// 60% deep navy, 30% sage, 10% warm gold.
abstract final class AppColors {
  static const Color navy = Color(0xFF0B1325);
  static const Color navyDeep = Color(0xFF070D1A);
  static const Color surface = Color(0xFF101B2F);
  static const Color surfaceRaised = Color(0xFF14203A);

  static const Color sage = Color(0xFFA9CDBE);
  static const Color sageLight = Color(0xFFC6E0D5);
  static const Color mist = Color(0xFF93AFA2);
  static const Color mistDim = Color(0xFF7B948A);

  static const Color accent = Color(0xFFF2B53A);
  static const Color accentDeep = Color(0xFFD89E27);

  static const Color white = Color(0xFFF7FAF8);
  static const Color danger = Color(0xFFFFB4A2);
}

abstract final class AppTheme {
  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: AppColors.accent,
      onPrimary: AppColors.navy,
      secondary: AppColors.sage,
      onSecondary: AppColors.navy,
      surface: AppColors.surface,
      onSurface: AppColors.white,
      error: AppColors.danger,
      onError: AppColors.navy,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.navy,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.navy,
        selectionColor: AppColors.navy.withValues(alpha: 0.22),
        selectionHandleColor: AppColors.navy,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.sage,
        contentTextStyle: const TextStyle(
          color: AppColors.navy,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
