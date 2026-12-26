import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Semantic color tokens for Anivermaru's main navigation surfaces.
/// Mini-games may define their own dedicated palettes while main tabs share this
/// system to keep typography, spacing and contrast consistent.
abstract final class AppColors {
  static const ink = Color(0xff293f39);
  static const inkMuted = Color(0xff495c52);
  static const cream = Color(0xfffaf6ee);
  static const surface = Color(0xffffffff);
  static const surfaceWarm = Color(0xfff4eee2);
  static const surfaceTint = Color(0xffedf4ed);
  static const surfaceLavender = Color(0xfff4eefa);
  static const green = Color(0xff31594c);
  static const greenDeep = Color(0xff1e3c33);
  static const gold = Color(0xffe7c778);
  static const goldSoft = Color(0xffedd8a6);
  static const goldOnDark = Color(0xffffe9ad);
  static const border = Color(0xffd7cfc0);
  static const scrimDark = Color(0x52000000);
}

/// 4/8 dp spacing rhythm shared across cards, headers and section layouts.
abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
}

/// Consistent corner radii for cards, controls and badges.
abstract final class AppRadius {
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const card = 22.0;
}

/// Computes the WCAG 2.1 contrast ratio between [foreground] and [background].
double wcagContrastRatio(Color foreground, Color background) {
  final effectiveFg = foreground.a < 1
      ? Color.alphaBlend(foreground, background)
      : foreground;
  final l1 = effectiveFg.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Shared Material 3 theme using Fredoka for headings and Nunito for body copy.
abstract final class AppTheme {
  static const headingFont = 'Fredoka';
  static const bodyFont = 'Nunito';

  static TextStyle heading(
    double size, {
    FontWeight weight = FontWeight.w700,
    Color color = AppColors.ink,
    double? letterSpacing,
    double? height,
  }) => TextStyle(
    fontFamily: headingFont,
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: letterSpacing,
    height: height,
  );

  static ThemeData light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.green,
          surface: AppColors.cream,
        ).copyWith(
          primary: AppColors.green,
          onPrimary: Colors.white,
          surface: AppColors.cream,
          onSurface: AppColors.ink,
          onSurfaceVariant: AppColors.inkMuted,
          outlineVariant: AppColors.border,
        );

    return ThemeData(
      useMaterial3: true,
      fontFamily: bodyFont,
      scaffoldBackgroundColor: AppColors.cream,
      colorScheme: scheme,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontFamily: headingFont,
          fontSize: 32,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
          letterSpacing: -.6,
        ),
        headlineMedium: TextStyle(
          fontFamily: headingFont,
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        headlineSmall: TextStyle(
          fontFamily: headingFont,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        titleLarge: TextStyle(
          fontFamily: headingFont,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        titleMedium: TextStyle(
          fontFamily: headingFont,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        bodyLarge: TextStyle(
          fontFamily: bodyFont,
          fontSize: 15,
          color: AppColors.ink,
          height: 1.4,
        ),
        bodyMedium: TextStyle(
          fontFamily: bodyFont,
          fontSize: 14,
          color: AppColors.ink,
          height: 1.4,
        ),
        bodySmall: TextStyle(
          fontFamily: bodyFont,
          fontSize: 12,
          color: AppColors.inkMuted,
          height: 1.35,
        ),
        labelLarge: TextStyle(
          fontFamily: bodyFont,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        labelMedium: TextStyle(
          fontFamily: bodyFont,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.green.withValues(alpha: .15),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.green : AppColors.inkMuted,
            size: 24,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: bodyFont,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? AppColors.green : AppColors.inkMuted,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.greenDeep,
        contentTextStyle: const TextStyle(
          fontFamily: bodyFont,
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: AppColors.goldOnDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    );
  }
}
