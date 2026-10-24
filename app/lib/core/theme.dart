import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Marka: açık mavi (gök mavisi) ve beyaz. Ana renk beyaz zeminde okunur koyulukta seçildi
/// (WCAG AA); açık mavi tonları seçili/vurgulu alanlarda kullanılır.
abstract final class AppColors {
  static const sky = Color(0xFF0284C7); // ana renk (düğmeler, seçili öğe)
  static const skyLight = Color(0xFF38BDF8); // koyu temada ana renk
  static const skyContainer = Color(0xFFE0F2FE); // seçili/vurgulu zemin
  static const onSkyContainer = Color(0xFF0C4A6E);

  // Açık tema yüzeyleri: beyaz kartlar, çok açık mavimsi gri zemin
  static const background = Color(0xFFF5F8FC);
  static const surface = Colors.white;
  static const surfaceLow = Color(0xFFF8FAFD);
  static const surfaceHigh = Color(0xFFF0F5FA);
  static const surfaceHighest = Color(0xFFE6EEF6);
  static const border = Color(0xFFE2E8F0);
  static const text = Color(0xFF0F172A);
  static const textMuted = Color(0xFF64748B);

  // Koyu tema: lacivert
  static const darkBackground = Color(0xFF0B1220);
  static const darkSurface = Color(0xFF111A2B);
  static const darkSurfaceHigh = Color(0xFF17233A);
  static const darkSurfaceHighest = Color(0xFF1F2D48);
  static const darkBorder = Color(0xFF26354F);
}

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ColorScheme _scheme(Brightness brightness) {
    final base = ColorScheme.fromSeed(seedColor: AppColors.sky, brightness: brightness);
    if (brightness == Brightness.light) {
      return base.copyWith(
        primary: AppColors.sky,
        onPrimary: Colors.white,
        primaryContainer: AppColors.skyContainer,
        onPrimaryContainer: AppColors.onSkyContainer,
        secondaryContainer: AppColors.skyContainer,
        onSecondaryContainer: AppColors.onSkyContainer,
        surface: AppColors.surface,
        onSurface: AppColors.text,
        onSurfaceVariant: AppColors.textMuted,
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: AppColors.surfaceLow,
        surfaceContainer: AppColors.background,
        surfaceContainerHigh: AppColors.surfaceHigh,
        surfaceContainerHighest: AppColors.surfaceHighest,
        outline: const Color(0xFF94A3B8),
        outlineVariant: AppColors.border,
        surfaceTint: Colors.transparent,
      );
    }
    return base.copyWith(
      primary: AppColors.skyLight,
      onPrimary: const Color(0xFF082F49),
      primaryContainer: const Color(0xFF0C4A6E),
      onPrimaryContainer: AppColors.skyContainer,
      secondaryContainer: const Color(0xFF0C4A6E),
      onSecondaryContainer: AppColors.skyContainer,
      surface: AppColors.darkSurface,
      surfaceContainerLowest: AppColors.darkBackground,
      surfaceContainerLow: AppColors.darkSurface,
      surfaceContainer: AppColors.darkBackground,
      surfaceContainerHigh: AppColors.darkSurfaceHigh,
      surfaceContainerHighest: AppColors.darkSurfaceHighest,
      outlineVariant: AppColors.darkBorder,
      surfaceTint: Colors.transparent,
    );
  }

  static ThemeData _build(Brightness brightness) {
    final scheme = _scheme(brightness);
    final light = brightness == Brightness.light;
    final background = light ? AppColors.background : AppColors.darkBackground;
    final border = BorderSide(color: scheme.outlineVariant);
    final radius12 = BorderRadius.circular(12);
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = GoogleFonts.interTextTheme(base.textTheme);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      textTheme: text.copyWith(
        headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
        shape: Border(bottom: border),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: border),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: light ? AppColors.surfaceLow : AppColors.darkSurfaceHigh,
        border: OutlineInputBorder(borderRadius: radius12, borderSide: border),
        enabledBorder: OutlineInputBorder(borderRadius: radius12, borderSide: border),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius12,
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radius12),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radius12),
          side: border,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: radius12)),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: border,
        selectedColor: scheme.primaryContainer,
        backgroundColor: scheme.surface,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
        selectedIconTheme: IconThemeData(color: scheme.primary),
        selectedLabelTextStyle: text.labelLarge?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(scheme.surfaceContainerHigh),
        headingTextStyle: text.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: scheme.onSurfaceVariant,
        ),
        dividerThickness: 1,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: radius12),
        selectedColor: scheme.primary,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: radius12),
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: scheme.primary,
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        dividerColor: scheme.outlineVariant,
      ),
    );
  }
}
