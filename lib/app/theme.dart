import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const _light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF2A6E47),
    onPrimary: Color(0xFFF1FBF4),
    primaryContainer: Color(0xFFD2E8D7),
    onPrimaryContainer: Color(0xFF12341F),
    secondary: Color(0xFF6C6C70),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE9E9EB),
    onSecondaryContainer: Color(0xFF26262A),
    tertiary: Color(0xFF5C5F64),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFE6E7E9),
    onTertiaryContainer: Color(0xFF232528),
    error: Color(0xFFC4483A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF410002),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1C1C1E),
    surfaceContainerLowest: Color(0xFFF1F1F2),
    surfaceContainerLow: Color(0xFFFAFAFB),
    surfaceContainer: Color(0xFFF6F6F7),
    surfaceContainerHighest: Color(0xFFEDEDEE),
    onSurfaceVariant: Color(0xFF67676C),
    outline: Color(0xFFD9D9DC),
    outlineVariant: Color(0xFFC3C3C7),
  );

  static const _dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF55B07A),
    onPrimary: Color(0xFF0D2817),
    primaryContainer: Color(0xFF1E4430),
    onPrimaryContainer: Color(0xFFCDE7D4),
    secondary: Color(0xFFB7B7BC),
    onSecondary: Color(0xFF242427),
    secondaryContainer: Color(0xFF323234),
    onSecondaryContainer: Color(0xFFD5D5D9),
    tertiary: Color(0xFFA6AAAF),
    onTertiary: Color(0xFF1B1D20),
    tertiaryContainer: Color(0xFF2B2D30),
    onTertiaryContainer: Color(0xFFD7DADD),
    error: Color(0xFFE57A6B),
    onError: Color(0xFF3A2A00),
    errorContainer: Color(0xFF5C1D18),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF17181A),
    onSurface: Color(0xFFE4E4E6),
    surfaceContainerLowest: Color(0xFF101112),
    surfaceContainerLow: Color(0xFF131415),
    surfaceContainer: Color(0xFF17181A),
    surfaceContainerHighest: Color(0xFF1D1F21),
    onSurfaceVariant: Color(0xFF9B9BA0),
    outline: Color(0xFF3B3B3F),
    outlineVariant: Color(0xFF505054),
  );

  static ThemeData get light => _theme(_light);

  static ThemeData get dark => _theme(_dark);

  /// Red accent for the budget-ceiling highlight (summary card and chart line).
  static Color ceilingAccent(ColorScheme scheme) => scheme.error;

  /// Amber accent for the monthly-goal highlight (summary card and chart
  /// line), tuned per brightness to stay readable on the card surfaces.
  static Color goalAccent(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark
          ? const Color(0xFFF2BC30)
          : const Color(0xFFDFA400);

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
