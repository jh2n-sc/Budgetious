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

  test('app bars share a consistent bottom separator', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final appBarTheme = theme.appBarTheme;
      final shape = appBarTheme.shape as Border?;
      expect(appBarTheme.scrolledUnderElevation, 0);
      expect(shape, isNotNull);
      expect(shape!.bottom, isA<BorderSide>());
      expect(shape.bottom.color, theme.colorScheme.outlineVariant);
    }
  });
}
