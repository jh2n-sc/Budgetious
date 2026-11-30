import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppSettings', () {
    test('defaults to USD and system theme', () {
      const settings = AppSettings();

      expect(settings.currencyCode, 'USD');
      expect(settings.themeMode, ThemeMode.system);
    });

    test('defaults to enabled timestamped backups', () {
      const settings = AppSettings();

      expect(settings.backupBeforeSync, isTrue);
      expect(settings.backupStrategy, BackupStrategy.timestamped);
      expect(settings.backupMaxCount, defaultBackupCount);
    });

    test('copyWith updates only the provided fields', () {
      const settings = AppSettings();

      final currency = settings.copyWith(currencyCode: 'PHP');
      expect(currency.currencyCode, 'PHP');
      expect(currency.themeMode, ThemeMode.system);

      final theme = currency.copyWith(themeMode: ThemeMode.dark);
      expect(theme.currencyCode, 'PHP');
      expect(theme.themeMode, ThemeMode.dark);
    });

    test('values compare by content', () {
      expect(
        const AppSettings(currencyCode: 'EUR', themeMode: ThemeMode.light),
        const AppSettings(currencyCode: 'EUR', themeMode: ThemeMode.light),
      );
      expect(
        const AppSettings(currencyCode: 'EUR'),
        isNot(const AppSettings(currencyCode: 'GBP')),
      );
      expect(
        const AppSettings(backupMaxCount: 3),
        isNot(const AppSettings(backupMaxCount: 5)),
      );
    });

    test('copyWith updates backup preferences only', () {
      const settings = AppSettings();

      final updated = settings.copyWith(
        backupBeforeSync: false,
        backupStrategy: BackupStrategy.single,
        backupMaxCount: 10,
      );

      expect(updated.backupBeforeSync, isFalse);
      expect(updated.backupStrategy, BackupStrategy.single);
      expect(updated.backupMaxCount, 10);
      expect(updated.currencyCode, settings.currencyCode);
    });
  });

  group('backupStrategyFromName', () {
    test('maps persisted names', () {
      expect(backupStrategyFromName('single'), BackupStrategy.single);
      expect(
        backupStrategyFromName('timestamped'),
        BackupStrategy.timestamped,
      );
    });

    test('falls back to timestamped for missing or unknown values', () {
      expect(backupStrategyFromName(null), BackupStrategy.timestamped);
      expect(backupStrategyFromName('mirror'), BackupStrategy.timestamped);
    });
  });

  group('clampBackupCount', () {
    test('clamps to the supported range', () {
      expect(clampBackupCount(-3), minBackupCount);
      expect(clampBackupCount(0), minBackupCount);
      expect(clampBackupCount(5), 5);
      expect(clampBackupCount(999), maxBackupCount);
    });
  });

  group('themeModeFromName', () {
    test('maps persisted names', () {
      expect(themeModeFromName('light'), ThemeMode.light);
      expect(themeModeFromName('dark'), ThemeMode.dark);
      expect(themeModeFromName('system'), ThemeMode.system);
    });

    test('falls back to system for missing or unknown names', () {
      expect(themeModeFromName(null), ThemeMode.system);
      expect(themeModeFromName('sepia'), ThemeMode.system);
    });
  });

  test('supported currencies include PHP and JPY', () {
    expect(supportedCurrencyCodes,
        containsAll(['USD', 'EUR', 'GBP', 'PHP', 'JPY']));
  });
}
