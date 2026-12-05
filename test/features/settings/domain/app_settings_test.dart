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
      expect(backupStrategyFromName('timestamped'), BackupStrategy.timestamped);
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
    expect(
      supportedCurrencyCodes,
      containsAll(['USD', 'EUR', 'GBP', 'PHP', 'JPY']),
    );
  });

  group('desktop settings', () {
    test('defaults to a neutral scale and no custom folders', () {
      const settings = AppSettings();

      expect(settings.customBackupDir, isNull);
      expect(settings.localSyncFolderPath, isNull);
      expect(settings.preferredSyncProviderId, isNull);
      expect(settings.uiScale, defaultUiScale);
      expect(settings.windowSizePreset, DesktopWindowSizePreset.auto);
    });

    test('copyWith sets desktop fields', () {
      const settings = AppSettings();

      final updated = settings.copyWith(
        customBackupDir: '/tmp/backups',
        localSyncFolderPath: '/tmp/sync',
        preferredSyncProviderId: 'dropbox',
        uiScale: 1.25,
        windowSizePreset: DesktopWindowSizePreset.large,
      );

      expect(updated.customBackupDir, '/tmp/backups');
      expect(updated.localSyncFolderPath, '/tmp/sync');
      expect(updated.preferredSyncProviderId, 'dropbox');
      expect(updated.uiScale, 1.25);
      expect(updated.windowSizePreset, DesktopWindowSizePreset.large);
      // Unrelated fields are untouched.
      expect(updated.currencyCode, settings.currencyCode);
      expect(updated.backupMaxCount, settings.backupMaxCount);
    });

    test('copyWith clears nullable paths only when asked to', () {
      const settings = AppSettings(
        customBackupDir: '/tmp/backups',
        localSyncFolderPath: '/tmp/sync',
        preferredSyncProviderId: 'google_drive',
      );

      // Omitting a field keeps the stored value.
      final untouched = settings.copyWith(uiScale: 1.1);
      expect(untouched.customBackupDir, '/tmp/backups');
      expect(untouched.localSyncFolderPath, '/tmp/sync');
      expect(untouched.preferredSyncProviderId, 'google_drive');

      final cleared = settings.copyWith(
        clearCustomBackupDir: true,
        clearLocalSyncFolderPath: true,
        clearPreferredSyncProviderId: true,
      );
      expect(cleared.customBackupDir, isNull);
      expect(cleared.localSyncFolderPath, isNull);
      expect(cleared.preferredSyncProviderId, isNull);

      // A clear flag wins over a simultaneously supplied value.
      final both = settings.copyWith(
        customBackupDir: '/tmp/other',
        clearCustomBackupDir: true,
      );
      expect(both.customBackupDir, isNull);
    });

    test('values compare by content including desktop fields', () {
      expect(
        const AppSettings(customBackupDir: '/tmp/a', uiScale: 1.1),
        const AppSettings(customBackupDir: '/tmp/a', uiScale: 1.1),
      );
      expect(
        const AppSettings(customBackupDir: '/tmp/a'),
        isNot(const AppSettings(customBackupDir: '/tmp/b')),
      );
      expect(
        const AppSettings(uiScale: 1.1),
        isNot(const AppSettings(uiScale: 1.25)),
      );
      expect(
        const AppSettings(windowSizePreset: DesktopWindowSizePreset.standard),
        isNot(const AppSettings()),
      );
      expect(
        const AppSettings(customBackupDir: '/tmp/a', uiScale: 1.1).hashCode,
        const AppSettings(customBackupDir: '/tmp/a', uiScale: 1.1).hashCode,
      );
    });
  });

  group('clampUiScale', () {
    test('keeps supported values untouched', () {
      for (final scale in supportedUiScales) {
        expect(clampUiScale(scale), scale);
      }
    });

    test('clamps outside the supported range', () {
      expect(clampUiScale(0.1), minUiScale);
      expect(clampUiScale(9), maxUiScale);
      expect(clampUiScale(-1), minUiScale);
    });

    test('falls back to the default for non-finite values', () {
      expect(clampUiScale(double.nan), defaultUiScale);
      expect(clampUiScale(double.infinity), defaultUiScale);
      expect(clampUiScale(double.negativeInfinity), defaultUiScale);
    });
  });

  group('windowSizePresetFromName', () {
    test('maps persisted names', () {
      expect(
        windowSizePresetFromName('standard'),
        DesktopWindowSizePreset.standard,
      );
      expect(windowSizePresetFromName('large'), DesktopWindowSizePreset.large);
      expect(
        windowSizePresetFromName('maximized'),
        DesktopWindowSizePreset.maximized,
      );
      expect(windowSizePresetFromName('auto'), DesktopWindowSizePreset.auto);
    });

    test('falls back to auto for missing or unknown values', () {
      expect(windowSizePresetFromName(null), DesktopWindowSizePreset.auto);
      expect(windowSizePresetFromName('huge'), DesktopWindowSizePreset.auto);
    });
  });
}
