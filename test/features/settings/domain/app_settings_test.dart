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

  group('SyncedSettings', () {
    test('reports emptiness by currency and month start day only', () {
      expect(const SyncedSettings().isEmpty, isTrue);
      expect(const SyncedSettings(currencyCode: 'EUR').isEmpty, isFalse);
      expect(const SyncedSettings(monthStartDay: 15).isEmpty, isFalse);
      // A bare timestamp carries no setting, so it counts as empty.
      expect(
        SyncedSettings(updatedAt: DateTime.utc(2026, 5, 1)).isEmpty,
        isTrue,
      );
    });

    test('knows when it still holds untouched defaults', () {
      expect(const SyncedSettings().hasNonDefaultValues, isFalse);
      expect(
        const SyncedSettings(currencyCode: defaultCurrencyCode)
            .hasNonDefaultValues,
        isFalse,
      );
      expect(
        const SyncedSettings(monthStartDay: defaultMonthStartDay)
            .hasNonDefaultValues,
        isFalse,
      );
      expect(
        const SyncedSettings(currencyCode: 'EUR').hasNonDefaultValues,
        isTrue,
      );
      expect(
        const SyncedSettings(monthStartDay: 15).hasNonDefaultValues,
        isTrue,
      );
    });

    test('copyWith updates only the provided fields', () {
      const settings = SyncedSettings(currencyCode: 'EUR', monthStartDay: 15);

      final currency = settings.copyWith(currencyCode: 'GBP');
      expect(currency.currencyCode, 'GBP');
      expect(currency.monthStartDay, 15);

      final stamped = settings.copyWith(updatedAt: DateTime.utc(2026, 5, 1));
      expect(stamped.updatedAt, DateTime.utc(2026, 5, 1));
      expect(stamped.currencyCode, 'EUR');
    });

    test('copyWith clears the timestamp only when asked to', () {
      final settings = SyncedSettings(
        currencyCode: 'EUR',
        updatedAt: DateTime.utc(2026, 5, 1),
      );

      expect(settings.copyWith(monthStartDay: 2).updatedAt, isNotNull);
      expect(settings.copyWith(clearUpdatedAt: true).updatedAt, isNull);
      // An explicit timestamp beats nothing, and clearing beats a value.
      expect(
        settings
            .copyWith(
              updatedAt: DateTime.utc(2027, 1, 1),
              clearUpdatedAt: true,
            )
            .updatedAt,
        isNull,
      );
    });

    test('toJson keeps only the fields that are set', () {
      expect(const SyncedSettings().toJson(), isEmpty);

      final json = SyncedSettings(
        currencyCode: 'PHP',
        monthStartDay: 20,
        updatedAt: DateTime.utc(2026, 5, 1, 12, 30),
      ).toJson();

      expect(json, {
        'currencyCode': 'PHP',
        'monthStartDay': 20,
        'updatedAt': '2026-05-01T12:30:00.000Z',
      });
      expect(
        const SyncedSettings(currencyCode: 'EUR').toJson(),
        {'currencyCode': 'EUR'},
      );
    });

    test('toJson stores a local timestamp as UTC', () {
      final json = SyncedSettings(
        currencyCode: 'EUR',
        updatedAt: DateTime.utc(2026, 5, 1, 12),
      ).toJson();

      expect(json['updatedAt'], DateTime.utc(2026, 5, 1, 12).toIso8601String());
      expect(
        SyncedSettings.fromJson(json)!.updatedAt,
        DateTime.utc(2026, 5, 1, 12),
      );
    });

    test('fromJson round-trips a populated map', () {
      final original = SyncedSettings(
        currencyCode: 'JPY',
        monthStartDay: 25,
        updatedAt: DateTime.utc(2026, 5, 1, 8),
      );

      expect(SyncedSettings.fromJson(original.toJson()), original);
    });

    test('sanitized drops an unsupported currency and clamps the day', () {
      final sanitized = SyncedSettings.sanitized(
        currencyCode: 'XYZ',
        monthStartDay: 99,
        updatedAt: DateTime.utc(2026, 5, 1, 8),
      );

      expect(sanitized.currencyCode, isNull);
      expect(sanitized.monthStartDay, maxMonthStartDay);
      expect(sanitized.updatedAt, DateTime.utc(2026, 5, 1, 8));
    });

    test('sanitized keeps supported values unchanged', () {
      final sanitized = SyncedSettings.sanitized(
        currencyCode: 'GBP',
        monthStartDay: 5,
      );

      expect(sanitized,
          const SyncedSettings(currencyCode: 'GBP', monthStartDay: 5));
    });

    test('fromJson rejects values that are not a map', () {
      expect(SyncedSettings.fromJson(null), isNull);
      expect(SyncedSettings.fromJson('string'), isNull);
      expect(SyncedSettings.fromJson(<Object>[1, 2]), isNull);
      expect(SyncedSettings.fromJson(42), isNull);
    });

    test('fromJson returns null when nothing usable is present', () {
      expect(SyncedSettings.fromJson(<String, Object?>{}), isNull);
      expect(
        SyncedSettings.fromJson(<String, Object?>{
          'updatedAt': '2026-05-01T12:00:00Z',
        }),
        isNull,
      );
      // Unsupported and mistyped values never survive on their own.
      expect(
        SyncedSettings.fromJson(<String, Object?>{'currencyCode': 'XYZ'}),
        isNull,
      );
      expect(
        SyncedSettings.fromJson(<String, Object?>{'currencyCode': 7}),
        isNull,
      );
    });

    test('fromJson drops an unsupported currency but keeps the rest', () {
      final parsed = SyncedSettings.fromJson(<String, Object?>{
        'currencyCode': 'XYZ',
        'monthStartDay': 10,
      });

      expect(parsed!.currencyCode, isNull);
      expect(parsed.monthStartDay, 10);
    });

    test('fromJson clamps an out-of-range month start day', () {
      expect(
        SyncedSettings.fromJson(<String, Object?>{'monthStartDay': 0})
            ?.monthStartDay,
        minMonthStartDay,
      );
      expect(
        SyncedSettings.fromJson(<String, Object?>{'monthStartDay': -5})
            ?.monthStartDay,
        minMonthStartDay,
      );
      expect(
        SyncedSettings.fromJson(<String, Object?>{'monthStartDay': 99})
            ?.monthStartDay,
        maxMonthStartDay,
      );
      expect(
        SyncedSettings.fromJson(<String, Object?>{'monthStartDay': 15})
            ?.monthStartDay,
        15,
      );
    });

    test('fromJson accepts numeric and string month start days', () {
      expect(
        SyncedSettings.fromJson(<String, Object?>{'monthStartDay': 12.0})
            ?.monthStartDay,
        12,
      );
      expect(
        SyncedSettings.fromJson(<String, Object?>{'monthStartDay': '7'})
            ?.monthStartDay,
        7,
      );
      expect(
        SyncedSettings.fromJson(<String, Object?>{'monthStartDay': 'soon'}),
        isNull,
      );
      expect(
        SyncedSettings.fromJson(<String, Object?>{'monthStartDay': true}),
        isNull,
      );
    });

    test('fromJson tolerates a malformed updatedAt', () {
      final parsed = SyncedSettings.fromJson(<String, Object?>{
        'currencyCode': 'EUR',
        'updatedAt': 'not a date',
      });

      expect(parsed!.currencyCode, 'EUR');
      expect(parsed.updatedAt, isNull);

      expect(
        SyncedSettings.fromJson(<String, Object?>{
          'currencyCode': 'EUR',
          'updatedAt': 1234567890,
        })?.updatedAt,
        isNull,
      );
    });

    test('fromJson normalizes a parsed timestamp to UTC', () {
      final parsed = SyncedSettings.fromJson(<String, Object?>{
        'currencyCode': 'EUR',
        'updatedAt': '2026-05-01T12:00:00+02:00',
      });

      expect(parsed!.updatedAt!.isUtc, isTrue);
      expect(parsed.updatedAt, DateTime.utc(2026, 5, 1, 10));
    });

    test('values compare by content', () {
      final updatedAt = DateTime.utc(2026, 5, 1);

      expect(
        SyncedSettings(
            currencyCode: 'EUR', monthStartDay: 2, updatedAt: updatedAt),
        SyncedSettings(
            currencyCode: 'EUR', monthStartDay: 2, updatedAt: updatedAt),
      );
      expect(
        SyncedSettings(
                currencyCode: 'EUR', monthStartDay: 2, updatedAt: updatedAt)
            .hashCode,
        SyncedSettings(
                currencyCode: 'EUR', monthStartDay: 2, updatedAt: updatedAt)
            .hashCode,
      );
      expect(
        const SyncedSettings(currencyCode: 'EUR'),
        isNot(const SyncedSettings(currencyCode: 'GBP')),
      );
      expect(
        const SyncedSettings(monthStartDay: 2),
        isNot(const SyncedSettings(monthStartDay: 3)),
      );
      expect(
        SyncedSettings(updatedAt: DateTime.utc(2026)),
        isNot(SyncedSettings(updatedAt: DateTime.utc(2027))),
      );
      expect(const SyncedSettings(),
          isNot(const SyncedSettings(currencyCode: 'EUR')));
    });
  });

  group('AppSettings synced settings', () {
    test('defaults to no recorded sync timestamp', () {
      expect(const AppSettings().syncedSettingsUpdatedAt, isNull);
    });

    test('syncedSettings exposes currency, month start day and timestamp', () {
      final settings = AppSettings(
        currencyCode: 'PHP',
        monthStartDay: 20,
        syncedSettingsUpdatedAt: DateTime.utc(2026, 5, 1),
      );

      final synced = settings.syncedSettings;
      expect(synced.currencyCode, 'PHP');
      expect(synced.monthStartDay, 20);
      expect(synced.updatedAt, DateTime.utc(2026, 5, 1));
      expect(synced.isEmpty, isFalse);
    });

    test('syncedSettings of defaults holds defaults and no timestamp', () {
      final synced = const AppSettings().syncedSettings;

      expect(synced.currencyCode, defaultCurrencyCode);
      expect(synced.monthStartDay, defaultMonthStartDay);
      expect(synced.updatedAt, isNull);
      // Defaults are values, not the empty state, but they are non-syncing.
      expect(synced.isEmpty, isFalse);
      expect(synced.hasNonDefaultValues, isFalse);
    });

    test('copyWith stamps the sync timestamp and keeps it when omitted', () {
      const settings = AppSettings();
      final timestamp = DateTime.utc(2026, 5, 1);

      final stamped = settings.copyWith(syncedSettingsUpdatedAt: timestamp);
      expect(stamped.syncedSettingsUpdatedAt, timestamp);

      // Omitting the field keeps the stored value.
      expect(stamped.copyWith(currencyCode: 'EUR').syncedSettingsUpdatedAt,
          timestamp);
    });

    test('values compare by content including the sync timestamp', () {
      expect(
        AppSettings(syncedSettingsUpdatedAt: DateTime.utc(2026, 5, 1)),
        AppSettings(syncedSettingsUpdatedAt: DateTime.utc(2026, 5, 1)),
      );
      expect(
        AppSettings(syncedSettingsUpdatedAt: DateTime.utc(2026, 5, 1)),
        isNot(AppSettings(syncedSettingsUpdatedAt: DateTime.utc(2026, 5, 2))),
      );
      expect(
        AppSettings(syncedSettingsUpdatedAt: DateTime.utc(2026, 5, 1)),
        isNot(const AppSettings()),
      );
      expect(
        AppSettings(syncedSettingsUpdatedAt: DateTime.utc(2026, 5, 1)).hashCode,
        AppSettings(syncedSettingsUpdatedAt: DateTime.utc(2026, 5, 1)).hashCode,
      );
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
