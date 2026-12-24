import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData dark([AppThemePalette palette = AppThemePalette.emerald]) {
    final colorScheme = ColorScheme.dark(
      primary: palette.primaryDark,
      onPrimary: palette.onPrimaryDark,
      primaryContainer: palette.primaryContainerDark,
      onPrimaryContainer: palette.onPrimaryContainerDark,
      secondary: palette.secondaryDark,
      onSecondary: const Color(0xFF04202E),
      secondaryContainer: palette.primaryContainerDark,
      onSecondaryContainer: palette.onPrimaryContainerDark,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkText,
      surfaceContainerLowest: AppColors.darkBg,
      surfaceContainerLow: AppColors.darkSurface,
      surfaceContainer: AppColors.darkSurfaceElevated,
      surfaceContainerHigh: const Color(0xFF212B3B),
      outline: AppColors.darkBorder,
      outlineVariant: const Color(0xFF1E2837),
      error: AppColors.danger,
      onError: Colors.white,
    );

    return _build(
      colorScheme: colorScheme,
      scaffoldBg: AppColors.darkBg,
      surface: AppColors.darkSurface,
      border: AppColors.darkBorder,
      text: AppColors.darkText,
      textMuted: AppColors.darkTextMuted,
      overlayStyle: SystemUiOverlayStyle.light,
    );
  }

  static ThemeData light([AppThemePalette palette = AppThemePalette.emerald]) {
    final colorScheme = ColorScheme.light(
      primary: palette.primaryLight,
      onPrimary: Colors.white,
      primaryContainer: palette.primaryContainerLight,
      onPrimaryContainer: palette.onPrimaryContainerLight,
      secondary: palette.secondaryLight,
      onSecondary: Colors.white,
      secondaryContainer: palette.primaryContainerLight,
      onSecondaryContainer: palette.onPrimaryContainerLight,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightText,
      surfaceContainerLowest: AppColors.lightBg,
      surfaceContainerLow: AppColors.lightSurface,
      surfaceContainer: AppColors.lightSurfaceElevated,
      surfaceContainerHigh: const Color(0xFFE5EAF0),
      outline: AppColors.lightBorder,
      outlineVariant: const Color(0xFFEDF2F7),
      error: AppColors.danger,
      onError: Colors.white,
    );

    return _build(
      colorScheme: colorScheme,
      scaffoldBg: AppColors.lightBg,
      surface: AppColors.lightSurface,
      border: AppColors.lightBorder,
      text: AppColors.lightText,
      textMuted: AppColors.lightTextMuted,
      overlayStyle: SystemUiOverlayStyle.dark,
    );
  }

  static ThemeData _build({
    required ColorScheme colorScheme,
    required Color scaffoldBg,
    required Color surface,
    required Color border,
    required Color text,
    required Color textMuted,
    required SystemUiOverlayStyle overlayStyle,
  }) {
    final radius = BorderRadius.circular(16);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: overlayStyle,
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: border.withValues(alpha: 0.7)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: TextStyle(color: textMuted, fontWeight: FontWeight.w400),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: colorScheme.primaryContainer,
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle:
            TextStyle(color: text, fontSize: 13, fontWeight: FontWeight.w500),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        showDragHandle: true,
        dragHandleColor: colorScheme.onSurface.withValues(alpha: 0.30),
        dragHandleSize: const Size(48, 5),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primaryContainer,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colorScheme.primary : textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? colorScheme.primary : textMuted,
          );
        }),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      textTheme: TextTheme(
        headlineSmall: TextStyle(
            color: text, fontWeight: FontWeight.w800, letterSpacing: -0.5),
        titleLarge: TextStyle(
            color: text, fontWeight: FontWeight.w700, letterSpacing: -0.3),
        titleMedium:
            TextStyle(color: text, fontWeight: FontWeight.w600, fontSize: 15.5),
        bodyLarge: TextStyle(color: text, fontSize: 15),
        bodyMedium: TextStyle(color: textMuted, fontSize: 13.5),
        labelSmall: TextStyle(
            color: textMuted, fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}
