import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// CastiGrain's warm, minimal palette.
///
/// Taupe (AF9F85) is the structural colour: it tints the canvas, fills quiet
/// panels and controls, and anchors headers and navigation. White surfaces sit
/// above it, while mustard is reserved for actions and attention indicators.
abstract final class AppColors {
  /// Main application background, a soft taupe-tinted warm neutral.
  static const Color canvas = Color(0xFFF3EEE5);

  /// Content surfaces that sit above [canvas].
  static const Color surface = Color(0xFFFFFFFF);

  /// Quiet panels, input fills, and supporting sections.
  static const Color surfaceMuted = Color(0xFFE9E2D6);

  /// Primary text.
  static const Color ink = Color(0xFF1A1916);

  /// Secondary text and supporting labels.
  static const Color inkSoft = Color(0xFF6F6A61);

  /// Supporting panels, selected controls, and quiet accents.
  static const Color taupe = Color(0xFFAF9F85);

  /// A lighter taupe wash for borders and selected states.
  static const Color taupeSoft = Color(0xFFE8E1D5);

  /// A whisper-light taupe tint for cards that should read warmer.
  static const Color taupeWash = Color(0xFFF6F1E8);

  /// Deep taupe for small text, icons, and outlines that need contrast.
  static const Color taupeDeep = Color(0xFF7E6E56);

  /// Primary action color and important highlights.
  static const Color accent = Color(0xFFF5CF60);

  /// Pressed/hover variant of [accent].
  static const Color accentDeep = Color(0xFFD9AC33);

  /// Dark mustard for text and icons that need stronger contrast.
  static const Color accentInk = Color(0xFF7A5B12);

  /// Dividers and subtle outlines.
  static const Color border = Color(0xFFE7E2D9);

  /// Errors and destructive actions.
  static const Color danger = Color(0xFFC44536);

  /// Positive status such as completed sales and healthy stock.
  static const Color success = Color(0xFF477A55);
}

/// Consistent spacing steps used across the interface.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// The single typographic scale used by every screen, card, widget, and modal.
abstract final class AppTextSizes {
  /// Screen and modal titles.
  static const double screenTitle = 22;

  /// Product/card titles and primary prices.
  static const double cardTitle = 17;

  /// Section headers within a screen or card.
  static const double sectionHeader = 15;

  /// Body copy, inputs, and button labels.
  static const double body = 14;

  /// Metadata, stock counts, and captions.
  static const double caption = 12;
}

/// Font weights paired with [AppTextSizes].
abstract final class AppFontWeights {
  static const FontWeight bold = FontWeight.w700;
  static const FontWeight semiBold = FontWeight.w600;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight regular = FontWeight.w400;
}

abstract final class AppTheme {
  static ThemeData get light {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.accent,
      onPrimary: AppColors.ink,
      primaryContainer: AppColors.accent,
      onPrimaryContainer: AppColors.ink,
      secondary: AppColors.taupe,
      onSecondary: AppColors.ink,
      secondaryContainer: AppColors.taupeSoft,
      onSecondaryContainer: AppColors.ink,
      tertiary: AppColors.success,
      onTertiary: AppColors.surface,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.inkSoft,
      outline: AppColors.border,
      outlineVariant: AppColors.border,
      error: AppColors.danger,
      onError: AppColors.surface,
      shadow: Color(0x1A1A1916),
      scrim: Color(0x661A1916),
      inverseSurface: AppColors.ink,
      onInverseSurface: AppColors.surface,
      inversePrimary: AppColors.accent,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvas,
      splashFactory: InkSparkle.splashFactory,
    );

    final textTheme = base.textTheme
        .apply(
          bodyColor: AppColors.ink,
          displayColor: AppColors.ink,
          fontFamily: 'Roboto',
        )
        .copyWith(
          headlineMedium: const TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.screenTitle,
            fontWeight: AppFontWeights.bold,
            letterSpacing: -0.5,
            height: 1.2,
          ),
          titleLarge: const TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.cardTitle,
            fontWeight: AppFontWeights.bold,
            letterSpacing: -0.2,
            height: 1.25,
          ),
          titleMedium: const TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.sectionHeader,
            fontWeight: AppFontWeights.semiBold,
            height: 1.3,
          ),
          bodyLarge: const TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.medium,
            height: 1.45,
          ),
          bodyMedium: const TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.medium,
            height: 1.45,
          ),
          bodySmall: const TextStyle(
            color: AppColors.inkSoft,
            fontSize: AppTextSizes.caption,
            fontWeight: AppFontWeights.regular,
            height: 1.4,
          ),
          labelLarge: const TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.semiBold,
          ),
          labelMedium: const TextStyle(
            color: AppColors.inkSoft,
            fontSize: AppTextSizes.caption,
            fontWeight: AppFontWeights.medium,
            letterSpacing: 0.1,
          ),
        );

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      iconTheme: const IconThemeData(color: AppColors.inkSoft, size: 22),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.ink,
        selectionColor: AppColors.accent.withValues(alpha: 0.45),
        selectionHandleColor: AppColors.ink,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: AppColors.ink),
        titleTextStyle: TextStyle(
          color: AppColors.ink,
          fontSize: AppTextSizes.screenTitle,
          fontWeight: AppFontWeights.bold,
          letterSpacing: -0.5,
        ),
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.ink,
          disabledBackgroundColor: AppColors.border,
          disabledForegroundColor: AppColors.inkSoft,
          elevation: 0,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.semiBold,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.ink,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          textStyle: const TextStyle(
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.semiBold,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: const BorderSide(color: AppColors.border),
          textStyle: const TextStyle(
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.semiBold,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.ink,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        hintStyle: const TextStyle(
          color: AppColors.inkSoft,
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.medium,
        ),
        labelStyle: const TextStyle(
          color: AppColors.inkSoft,
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.medium,
        ),
        floatingLabelStyle: const TextStyle(
          color: AppColors.inkSoft,
          fontSize: AppTextSizes.caption,
          fontWeight: AppFontWeights.medium,
        ),
        prefixIconColor: AppColors.inkSoft,
        suffixIconColor: AppColors.inkSoft,
        border: _fieldBorder(AppColors.border),
        enabledBorder: _fieldBorder(AppColors.border),
        focusedBorder: _fieldBorder(AppColors.ink, width: 1.4),
        errorBorder: _fieldBorder(AppColors.danger),
        focusedErrorBorder: _fieldBorder(AppColors.danger, width: 1.6),
        disabledBorder: _fieldBorder(AppColors.border),
        errorStyle: const TextStyle(
          color: AppColors.danger,
          fontSize: AppTextSizes.caption,
          fontWeight: AppFontWeights.medium,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(
          color: AppColors.surface,
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.medium,
        ),
        actionTextColor: AppColors.accent,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titleTextStyle: const TextStyle(
          color: AppColors.ink,
          fontSize: AppTextSizes.screenTitle,
          fontWeight: AppFontWeights.bold,
        ),
        contentTextStyle: const TextStyle(
          color: AppColors.inkSoft,
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.medium,
          height: 1.5,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        textStyle: const TextStyle(
          color: AppColors.ink,
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.medium,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      dividerColor: AppColors.border,
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.taupeDeep,
        linearTrackColor: AppColors.surfaceMuted,
        circularTrackColor: AppColors.surfaceMuted,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.accent
              : AppColors.surface,
        ),
        checkColor: const WidgetStatePropertyAll(AppColors.ink),
        side: const BorderSide(color: AppColors.taupe, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.ink
              : AppColors.surface,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.accent
              : AppColors.surfaceMuted,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(AppColors.border),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.ink
              : AppColors.taupe,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(
          color: AppColors.surface,
          fontSize: AppTextSizes.caption,
          fontWeight: AppFontWeights.medium,
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          AppColors.taupe.withValues(alpha: 0.55),
        ),
        radius: const Radius.circular(8),
        thickness: const WidgetStatePropertyAll(5),
      ),
    );
  }

  static OutlineInputBorder _fieldBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
