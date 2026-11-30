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
    secondaryContainer: Color(0xFFD2E8D7),
    onSecondaryContainer: Color(0xFF12341F),
    tertiary: Color(0xFF3B6FA8),
    onTertiary: Color(0xFFF1FBF4),
    error: Color(0xFFC4483A),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFBFDFB),
    onSurface: Color(0xFF1E2B22),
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
    secondaryContainer: Color(0xFF1E4430),
    onSecondaryContainer: Color(0xFFCDE7D4),
    tertiary: Color(0xFF6E9BD1),
    onTertiary: Color(0xFF0D2817),
    error: Color(0xFFE57A6B),
    onError: Color(0xFF3A2A00),
    surface: Color(0xFF1D2620),
    onSurface: Color(0xFFE3EAE4),
    surfaceContainerHighest: Color(0xFF26312A),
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
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
    );
  }
}
