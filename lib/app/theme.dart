import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const _light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF2A6E47),
    onPrimary: Color(0xFFF1FBF4),
    primaryContainer: Color(0xFFD2E8D7),
    onPrimaryContainer: Color(0xFF12341F),
    secondary: Color(0xFFE0A400),
    onSecondary: Color(0xFF3A2A00),
    secondaryContainer: Color(0xFFFFF0C2),
    onSecondaryContainer: Color(0xFF3A2A00),
    tertiary: Color(0xFF3B6FA8),
    onTertiary: Color(0xFFF1FBF4),
    tertiaryContainer: Color(0xFFDCEAFF),
    onTertiaryContainer: Color(0xFF102A47),
    error: Color(0xFFC4483A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF410002),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1E2B22),
    surfaceContainerLowest: Color(0xFFF3F7F4),
    surfaceContainerLow: Color(0xFFF7FAF8),
    surfaceContainer: Color(0xFFF7FAF8),
    surfaceContainerHighest: Color(0xFFEFF3EF),
    onSurfaceVariant: Color(0xFF5F6E62),
    outline: Color(0xFFD5DED6),
    outlineVariant: Color(0xFFBCC9BE),
  );

  static const _dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF55B07A),
    onPrimary: Color(0xFF0D2817),
    primaryContainer: Color(0xFF1E4430),
    onPrimaryContainer: Color(0xFFCDE7D4),
    secondary: Color(0xFFF2BC30),
    onSecondary: Color(0xFF2E2200),
    secondaryContainer: Color(0xFF433100),
    onSecondaryContainer: Color(0xFFFFE08D),
    tertiary: Color(0xFF6E9BD1),
    onTertiary: Color(0xFF0D2817),
    tertiaryContainer: Color(0xFF1C3552),
    onTertiaryContainer: Color(0xFFD0E4FF),
    error: Color(0xFFE57A6B),
    onError: Color(0xFF3A2A00),
    errorContainer: Color(0xFF5C1D18),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF151C18),
    onSurface: Color(0xFFE3EAE4),
    surfaceContainerLowest: Color(0xFF0A0E0C),
    surfaceContainerLow: Color(0xFF101614),
    surfaceContainer: Color(0xFF151C18),
    surfaceContainerHighest: Color(0xFF1A211C),
    onSurfaceVariant: Color(0xFFA2B0A5),
    outline: Color(0xFF3A4A3E),
    outlineVariant: Color(0xFF55685A),
  );

  static ThemeData get light => _theme(_light);

  static ThemeData get dark => _theme(_dark);

  static ThemeData _theme(ColorScheme scheme) {
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: scheme.surfaceContainerLowest,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainerLow,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),
    );
  }
}
