import 'package:flutter/material.dart';

/// Desktop-only surfaces that have no Material role: the workspace canvas, the
/// Yubico-style left rail, its stadium navigation highlights and the storage /
/// sync status pill. Registered as a [ThemeExtension] so widgets read them from
/// `Theme.of(context)` without hardcoding brightness checks.
@immutable
class DesktopSurfaceTokens extends ThemeExtension<DesktopSurfaceTokens> {
  const DesktopSurfaceTokens({
    required this.canvasBackground,
    required this.sidebarBackground,
    required this.statusPillBackground,
    required this.statusPillForeground,
    required this.navActiveBackground,
    required this.navActiveForeground,
    required this.navHoverBackground,
  });

  /// Deep evergreen canvas / crisp sage canvas behind the workspace content.
  final Color canvasBackground;

  /// Olive-charcoal rail in dark mode, soft sage rail in light mode.
  final Color sidebarBackground;

  /// Bright sage pill at the top of the rail (Yubico's `USB` pill).
  final Color statusPillBackground;

  /// Text and icon color on the status pill.
  final Color statusPillForeground;

  /// Fill of the active stadium navigation item.
  final Color navActiveBackground;

  /// Label and icon color of the active stadium navigation item.
  final Color navActiveForeground;

  /// Hover tint for inactive navigation items.
  final Color navHoverBackground;

  static const DesktopSurfaceTokens light = DesktopSurfaceTokens(
    canvasBackground: Color(0xFFF3F6F3),
    sidebarBackground: Color(0xFFE7EFE9),
    statusPillBackground: Color(0xFFB8DDBF),
    statusPillForeground: Color(0xFF12341F),
    navActiveBackground: Color(0xFFD2E8D7),
    navActiveForeground: Color(0xFF12341F),
    navHoverBackground: Color(0x1412341F),
  );

  static const DesktopSurfaceTokens dark = DesktopSurfaceTokens(
    canvasBackground: Color(0xFF101210),
    sidebarBackground: Color(0xFF19201B),
    statusPillBackground: Color(0xFFA8CFA0),
    statusPillForeground: Color(0xFF102615),
    navActiveBackground: Color(0xFF2B3B2C),
    navActiveForeground: Color(0xFFE4EFE5),
    navHoverBackground: Color(0x1AE4EFE5),
  );

  /// Tokens for the current [Theme], falling back by brightness when the theme
  /// was built without the extension (e.g. a bare `ThemeData()` in a test).
  static DesktopSurfaceTokens of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<DesktopSurfaceTokens>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  DesktopSurfaceTokens copyWith({
    Color? canvasBackground,
    Color? sidebarBackground,
    Color? statusPillBackground,
    Color? statusPillForeground,
    Color? navActiveBackground,
    Color? navActiveForeground,
    Color? navHoverBackground,
  }) {
    return DesktopSurfaceTokens(
      canvasBackground: canvasBackground ?? this.canvasBackground,
      sidebarBackground: sidebarBackground ?? this.sidebarBackground,
      statusPillBackground: statusPillBackground ?? this.statusPillBackground,
      statusPillForeground: statusPillForeground ?? this.statusPillForeground,
      navActiveBackground: navActiveBackground ?? this.navActiveBackground,
      navActiveForeground: navActiveForeground ?? this.navActiveForeground,
      navHoverBackground: navHoverBackground ?? this.navHoverBackground,
    );
  }

  @override
  DesktopSurfaceTokens lerp(
    covariant ThemeExtension<DesktopSurfaceTokens>? other,
    double t,
  ) {
    if (other is! DesktopSurfaceTokens) {
      return this;
    }
    return DesktopSurfaceTokens(
      canvasBackground: Color.lerp(
        canvasBackground,
        other.canvasBackground,
        t,
      )!,
      sidebarBackground: Color.lerp(
        sidebarBackground,
        other.sidebarBackground,
        t,
      )!,
      statusPillBackground: Color.lerp(
        statusPillBackground,
        other.statusPillBackground,
        t,
      )!,
      statusPillForeground: Color.lerp(
        statusPillForeground,
        other.statusPillForeground,
        t,
      )!,
      navActiveBackground: Color.lerp(
        navActiveBackground,
        other.navActiveBackground,
        t,
      )!,
      navActiveForeground: Color.lerp(
        navActiveForeground,
        other.navActiveForeground,
        t,
      )!,
      navHoverBackground: Color.lerp(
        navHoverBackground,
        other.navHoverBackground,
        t,
      )!,
    );
  }
}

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
      extensions: <ThemeExtension<dynamic>>[
        scheme.brightness == Brightness.dark
            ? DesktopSurfaceTokens.dark
            : DesktopSurfaceTokens.light,
      ],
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
