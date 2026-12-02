import 'package:budgetious/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('light theme exposes the canonical primary color', () {
    expect(AppTheme.light.colorScheme.primary, const Color(0xFF2A6E47));
    expect(AppTheme.light.colorScheme.onPrimary, const Color(0xFFF1FBF4));
    expect(AppTheme.light.useMaterial3, isTrue);
  });

  test('dark theme exposes the canonical primary color', () {
    expect(AppTheme.dark.colorScheme.primary, const Color(0xFF55B07A));
    expect(AppTheme.dark.colorScheme.onPrimary, const Color(0xFF0D2817));
    expect(AppTheme.dark.useMaterial3, isTrue);
  });

  test('light and dark themes differ in brightness', () {
    expect(AppTheme.light.colorScheme.brightness, Brightness.light);
    expect(AppTheme.dark.colorScheme.brightness, Brightness.dark);
  });

  test('app bars are seamless with the page canvas', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final appBarTheme = theme.appBarTheme;
      expect(appBarTheme.shape, isNull);
      expect(appBarTheme.elevation, 0);
      expect(appBarTheme.scrolledUnderElevation, 0);
      expect(appBarTheme.surfaceTintColor, Colors.transparent);
      expect(
        appBarTheme.backgroundColor,
        theme.colorScheme.surfaceContainerLowest,
      );
      expect(
        theme.scaffoldBackgroundColor,
        theme.colorScheme.surfaceContainerLowest,
      );
    }
  });

  test('light theme exposes warm container tokens', () {
    final scheme = AppTheme.light.colorScheme;
    expect(scheme.surfaceContainerLowest, const Color(0xFFF3F7F4));
    expect(scheme.surface, const Color(0xFFFFFFFF));
    expect(scheme.surfaceContainerLow, const Color(0xFFF7FAF8));
    expect(scheme.secondaryContainer, const Color(0xFFFFF0C2));
    expect(scheme.onSecondaryContainer, const Color(0xFF3A2A00));
    expect(scheme.tertiaryContainer, const Color(0xFFDCEAFF));
    expect(scheme.onTertiaryContainer, const Color(0xFF102A47));
    expect(scheme.errorContainer, const Color(0xFFFFDAD6));
    expect(scheme.onErrorContainer, const Color(0xFF410002));
  });

  test('dark theme exposes deep elevated container tokens', () {
    final scheme = AppTheme.dark.colorScheme;
    expect(scheme.surfaceContainerLowest, const Color(0xFF0A0E0C));
    expect(scheme.surfaceContainer, const Color(0xFF151C18));
    expect(scheme.secondaryContainer, const Color(0xFF433100));
    expect(scheme.onSecondaryContainer, const Color(0xFFFFE08D));
    expect(scheme.tertiaryContainer, const Color(0xFF1C3552));
    expect(scheme.onTertiaryContainer, const Color(0xFFD0E4FF));
    expect(scheme.errorContainer, const Color(0xFF5C1D18));
    expect(scheme.onErrorContainer, const Color(0xFFFFDAD6));
  });
}
