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

  test('app bars have a soft theme-matched bottom border', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final appBarTheme = theme.appBarTheme;
      final scheme = theme.colorScheme;
      final shape = appBarTheme.shape;

      expect(appBarTheme.backgroundColor, scheme.surfaceContainerLow);
      expect(appBarTheme.foregroundColor, scheme.onSurface);
      expect(shape, isA<Border>());
      expect(
        shape,
        Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
      );
      expect(appBarTheme.elevation, 0);
      expect(appBarTheme.scrolledUnderElevation, 0);
      expect(appBarTheme.surfaceTintColor, Colors.transparent);
      expect(theme.scaffoldBackgroundColor, scheme.surfaceContainerLowest);
    }
  });

  test('bottom sheets share a rounded, tint-free surface', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final bottomSheetTheme = theme.bottomSheetTheme;
      final scheme = theme.colorScheme;
      final shape = bottomSheetTheme.shape;

      expect(bottomSheetTheme.backgroundColor, scheme.surface);
      expect(bottomSheetTheme.surfaceTintColor, Colors.transparent);
      expect(bottomSheetTheme.showDragHandle, isTrue);
      expect(shape, isA<RoundedRectangleBorder>());
      expect(
        (shape! as RoundedRectangleBorder).borderRadius,
        const BorderRadius.vertical(top: Radius.circular(24)),
      );
    }
  });

  test('dialogs share a rounded, tint-free surface', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final dialogTheme = theme.dialogTheme;
      final scheme = theme.colorScheme;
      final shape = dialogTheme.shape;

      expect(dialogTheme.backgroundColor, scheme.surface);
      expect(dialogTheme.surfaceTintColor, Colors.transparent);
      expect(dialogTheme.elevation, 2);
      expect(shape, isA<RoundedRectangleBorder>());
      expect(
        (shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(24),
      );
    }
  });

  test('input decoration borders are rounded and theme-tinted', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final inputTheme = theme.inputDecorationTheme;
      const radius = BorderRadius.all(Radius.circular(12));

      final border = inputTheme.border;
      expect(border, isA<OutlineInputBorder>());
      expect((border! as OutlineInputBorder).borderRadius, radius);

      final enabledBorder = inputTheme.enabledBorder;
      expect(enabledBorder, isA<OutlineInputBorder>());
      expect((enabledBorder! as OutlineInputBorder).borderRadius, radius);
      expect(
        enabledBorder.borderSide,
        BorderSide(color: theme.colorScheme.outline),
      );

      final focusedBorder = inputTheme.focusedBorder;
      expect(focusedBorder, isA<OutlineInputBorder>());
      expect((focusedBorder! as OutlineInputBorder).borderRadius, radius);
      expect(
        focusedBorder.borderSide,
        BorderSide(color: theme.colorScheme.primary, width: 2),
      );

      final errorBorder = inputTheme.errorBorder;
      expect(errorBorder, isA<OutlineInputBorder>());
      expect((errorBorder! as OutlineInputBorder).borderRadius, radius);
      expect(
        errorBorder.borderSide,
        BorderSide(color: theme.colorScheme.error),
      );

      final focusedErrorBorder = inputTheme.focusedErrorBorder;
      expect(focusedErrorBorder, isA<OutlineInputBorder>());
      expect((focusedErrorBorder! as OutlineInputBorder).borderRadius, radius);
      expect(
        focusedErrorBorder.borderSide,
        BorderSide(color: theme.colorScheme.error, width: 2),
      );
    }
  });

  test('light theme exposes neutral container tokens', () {
    final scheme = AppTheme.light.colorScheme;
    expect(scheme.surfaceContainerLowest, const Color(0xFFF1F1F2));
    expect(scheme.surface, const Color(0xFFFFFFFF));
    expect(scheme.surfaceContainerLow, const Color(0xFFFAFAFB));
    expect(scheme.secondaryContainer, const Color(0xFFE9E9EB));
    expect(scheme.onSecondaryContainer, const Color(0xFF26262A));
    expect(scheme.tertiaryContainer, const Color(0xFFE6E7E9));
    expect(scheme.onTertiaryContainer, const Color(0xFF232528));
    expect(scheme.errorContainer, const Color(0xFFFFDAD6));
    expect(scheme.onErrorContainer, const Color(0xFF410002));
  });

  test('dark theme exposes deep elevated container tokens', () {
    final scheme = AppTheme.dark.colorScheme;
    expect(scheme.surfaceContainerLowest, const Color(0xFF101112));
    expect(scheme.surfaceContainer, const Color(0xFF17181A));
    expect(scheme.secondaryContainer, const Color(0xFF323234));
    expect(scheme.onSecondaryContainer, const Color(0xFFD5D5D9));
    expect(scheme.tertiaryContainer, const Color(0xFF2B2D30));
    expect(scheme.onTertiaryContainer, const Color(0xFFD7DADD));
    expect(scheme.errorContainer, const Color(0xFF5C1D18));
    expect(scheme.onErrorContainer, const Color(0xFFFFDAD6));
  });

  test('surfaces stay monotone while primary stays green', () {
    for (final scheme in [
      AppTheme.light.colorScheme,
      AppTheme.dark.colorScheme,
    ]) {
      // Primary is the green accent in both modes.
      expect(
          scheme.primary,
          scheme.brightness == Brightness.light
              ? const Color(0xFF2A6E47)
              : const Color(0xFF55B07A));

      // Backdrops and card fills are neutral grays: the red and blue
      // channels track the green channel, so no color tint leaks in.
      final surfaces = [
        scheme.surface,
        scheme.surfaceContainerLowest,
        scheme.surfaceContainerLow,
        scheme.surfaceContainer,
        scheme.surfaceContainerHighest,
      ];
      for (final color in surfaces) {
        final r = (color.value >> 16) & 0xFF;
        final g = (color.value >> 8) & 0xFF;
        final b = color.value & 0xFF;
        expect((r - g).abs() <= 2, isTrue, reason: '$color is not neutral');
        expect((g - b).abs() <= 2, isTrue, reason: '$color is not neutral');
      }
    }
  });
}
