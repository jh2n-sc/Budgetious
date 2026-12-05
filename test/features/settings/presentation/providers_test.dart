import 'dart:async';

import 'package:budgetious/features/settings/data/settings_repository.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSettingsRepository extends SettingsRepository {
  _FakeSettingsRepository(this.stored);

  AppSettings stored;

  @override
  Future<AppSettings> load() async => stored;

  @override
  Future<void> save(AppSettings settings) async {
    stored = settings;
  }
}

/// Repository whose [load] only completes when the test says so, so the
/// in-flight restore can be observed.
class _ControlledSettingsRepository extends SettingsRepository {
  final Completer<AppSettings> loadCompleter = Completer<AppSettings>();

  @override
  Future<AppSettings> load() => loadCompleter.future;

  @override
  Future<void> save(AppSettings settings) async {}
}

/// Repository whose [load] always fails, like unreadable preferences.
class _FailingSettingsRepository extends SettingsRepository {
  @override
  Future<AppSettings> load() async =>
      throw StateError('preferences unreadable');

  @override
  Future<void> save(AppSettings settings) async {}
}

void main() {
  test('starts with defaults before loading stored preferences', () {
    final container = ProviderContainer(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(
          _FakeSettingsRepository(const AppSettings()),
        ),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(settingsControllerProvider), const AppSettings());
  });

  test('restores stored preferences on build', () async {
    final repository = _FakeSettingsRepository(
      const AppSettings(currencyCode: 'PHP', themeMode: ThemeMode.dark),
    );
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    container.read(settingsControllerProvider);
    await pumpEventQueue();

    final settings = container.read(settingsControllerProvider);
    expect(settings.currencyCode, 'PHP');
    expect(settings.themeMode, ThemeMode.dark);
  });

  test('setCurrencyCode updates state and persists', () async {
    final repository = _FakeSettingsRepository(const AppSettings());
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    await container
        .read(settingsControllerProvider.notifier)
        .setCurrencyCode('JPY');

    expect(container.read(settingsControllerProvider).currencyCode, 'JPY');
    expect(repository.stored.currencyCode, 'JPY');
  });

  test('setThemeMode updates state and persists', () async {
    final repository = _FakeSettingsRepository(const AppSettings());
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    await container
        .read(settingsControllerProvider.notifier)
        .setThemeMode(ThemeMode.light);

    expect(
      container.read(settingsControllerProvider).themeMode,
      ThemeMode.light,
    );
    expect(repository.stored.themeMode, ThemeMode.light);
  });

  test('backup setters update state and persist', () async {
    final repository = _FakeSettingsRepository(const AppSettings());
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final controller = container.read(settingsControllerProvider.notifier);
    await controller.setBackupBeforeSync(enabled: false);
    await controller.setBackupStrategy(BackupStrategy.single);
    await controller.setBackupMaxCount(10);

    final state = container.read(settingsControllerProvider);
    expect(state.backupBeforeSync, isFalse);
    expect(state.backupStrategy, BackupStrategy.single);
    expect(state.backupMaxCount, 10);
    expect(repository.stored, state);
  });

  test('setBackupMaxCount clamps out-of-range values', () async {
    final repository = _FakeSettingsRepository(const AppSettings());
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    await container
        .read(settingsControllerProvider.notifier)
        .setBackupMaxCount(9999);

    expect(
      container.read(settingsControllerProvider).backupMaxCount,
      maxBackupCount,
    );
  });

  test('desktop path setters trim and persist', () async {
    final repository = _FakeSettingsRepository(const AppSettings());
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final controller = container.read(settingsControllerProvider.notifier);
    await controller.setCustomBackupDir('  /tmp/backups  ');
    await controller.setLocalSyncFolderPath(' /tmp/sync ');
    await controller.setPreferredSyncProviderId(' dropbox ');

    final state = container.read(settingsControllerProvider);
    expect(state.customBackupDir, '/tmp/backups');
    expect(state.localSyncFolderPath, '/tmp/sync');
    expect(state.preferredSyncProviderId, 'dropbox');
    expect(repository.stored, state);
  });

  test('desktop path setters clear on null or blank input', () async {
    final repository = _FakeSettingsRepository(
      const AppSettings(
        customBackupDir: '/tmp/backups',
        localSyncFolderPath: '/tmp/sync',
        preferredSyncProviderId: 'dropbox',
      ),
    );
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final controller = container.read(settingsControllerProvider.notifier);
    await controller.setCustomBackupDir(null);
    await controller.setLocalSyncFolderPath('   ');
    await controller.setPreferredSyncProviderId('');

    final state = container.read(settingsControllerProvider);
    expect(state.customBackupDir, isNull);
    expect(state.localSyncFolderPath, isNull);
    expect(state.preferredSyncProviderId, isNull);
    expect(repository.stored.customBackupDir, isNull);
    expect(repository.stored.localSyncFolderPath, isNull);
    expect(repository.stored.preferredSyncProviderId, isNull);
  });

  test('setUiScale clamps and persists', () async {
    final repository = _FakeSettingsRepository(const AppSettings());
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final controller = container.read(settingsControllerProvider.notifier);
    await controller.setUiScale(3.5);
    expect(container.read(settingsControllerProvider).uiScale, maxUiScale);

    await controller.setUiScale(0.2);
    expect(container.read(settingsControllerProvider).uiScale, minUiScale);

    await controller.setUiScale(1.1);
    expect(container.read(settingsControllerProvider).uiScale, 1.1);
    expect(repository.stored.uiScale, 1.1);
  });

  test('zoomIn and zoomOut step through the supported scales', () async {
    final repository = _FakeSettingsRepository(const AppSettings());
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final controller = container.read(settingsControllerProvider.notifier);
    expect(container.read(settingsControllerProvider).uiScale, defaultUiScale);

    await controller.zoomIn();
    expect(container.read(settingsControllerProvider).uiScale, 1.1);
    await controller.zoomIn();
    expect(container.read(settingsControllerProvider).uiScale, 1.25);

    await controller.zoomOut();
    expect(container.read(settingsControllerProvider).uiScale, 1.1);
    await controller.zoomOut();
    expect(container.read(settingsControllerProvider).uiScale, defaultUiScale);

    // Stepping past the ends stays pinned at the limits.
    await controller.zoomOut();
    expect(container.read(settingsControllerProvider).uiScale, minUiScale);
    await controller.zoomOut();
    expect(container.read(settingsControllerProvider).uiScale, minUiScale);

    await controller.setUiScale(maxUiScale);
    await controller.zoomIn();
    expect(container.read(settingsControllerProvider).uiScale, maxUiScale);
    expect(repository.stored.uiScale, maxUiScale);
  });

  test('zoomIn picks the next scale above an off-list value', () async {
    final repository = _FakeSettingsRepository(const AppSettings(uiScale: 1.2));
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    // Let the stored 1.2 load before stepping, otherwise defaults apply.
    container.read(settingsControllerProvider);
    await pumpEventQueue();
    expect(container.read(settingsControllerProvider).uiScale, 1.2);

    final controller = container.read(settingsControllerProvider.notifier);
    await controller.zoomIn();
    expect(container.read(settingsControllerProvider).uiScale, 1.25);

    await controller.setUiScale(1.2);
    await controller.zoomOut();
    expect(container.read(settingsControllerProvider).uiScale, 1.1);
  });

  test('resetZoom returns to the default scale', () async {
    final repository = _FakeSettingsRepository(const AppSettings(uiScale: 1.4));
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    await container.read(settingsControllerProvider.notifier).resetZoom();

    expect(container.read(settingsControllerProvider).uiScale, defaultUiScale);
    expect(repository.stored.uiScale, defaultUiScale);
  });

  test('setWindowSizePreset updates state and persists', () async {
    final repository = _FakeSettingsRepository(const AppSettings());
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    await container
        .read(settingsControllerProvider.notifier)
        .setWindowSizePreset(DesktopWindowSizePreset.maximized);

    expect(
      container.read(settingsControllerProvider).windowSizePreset,
      DesktopWindowSizePreset.maximized,
    );
    expect(
      repository.stored.windowSizePreset,
      DesktopWindowSizePreset.maximized,
    );
  });

  test('ensureLoaded waits for SettingsRepository.load to complete', () async {
    final repository = _ControlledSettingsRepository();
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final controller = container.read(settingsControllerProvider.notifier);
    expect(container.read(settingsControllerProvider).backupBeforeSync, isTrue);

    var loaded = false;
    final pending = controller.ensureLoaded().then((_) => loaded = true);

    await pumpEventQueue();
    expect(loaded, isFalse, reason: 'load() has not completed yet');
    // Defaults stay in effect while the restore is still in flight.
    expect(container.read(settingsControllerProvider).backupBeforeSync, isTrue);

    repository.loadCompleter.complete(
      const AppSettings(backupBeforeSync: false),
    );
    await pending;

    expect(loaded, isTrue);
    expect(
      container.read(settingsControllerProvider).backupBeforeSync,
      isFalse,
    );
  });

  test(
    'ensureLoaded completes cleanly when SettingsRepository.load throws',
    () async {
      final container = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(
            _FailingSettingsRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(settingsControllerProvider.notifier);

      await expectLater(controller.ensureLoaded(), completes);
      expect(container.read(settingsControllerProvider), const AppSettings());
    },
  );

  group('synced settings stamping', () {
    Future<ProviderContainer> loadedContainer(
      _FakeSettingsRepository repository,
    ) async {
      final container = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      container.read(settingsControllerProvider);
      await pumpEventQueue();
      return container;
    }

    test('setCurrencyCode stamps the sync timestamp', () async {
      final repository = _FakeSettingsRepository(const AppSettings());
      final container = await loadedContainer(repository);
      final before = DateTime.now().toUtc();

      await container
          .read(settingsControllerProvider.notifier)
          .setCurrencyCode('EUR');

      final after = DateTime.now().toUtc();
      final stamp =
          container.read(settingsControllerProvider).syncedSettingsUpdatedAt;
      expect(stamp, isNotNull);
      expect(stamp!.isUtc, isTrue);
      expect(stamp.isBefore(before), isFalse);
      expect(stamp.isAfter(after), isFalse);
      expect(repository.stored.syncedSettingsUpdatedAt, stamp);
    });

    test('setMonthStartDay stamps the sync timestamp', () async {
      final repository = _FakeSettingsRepository(const AppSettings());
      final container = await loadedContainer(repository);
      final before = DateTime.now().toUtc();

      await container
          .read(settingsControllerProvider.notifier)
          .setMonthStartDay(15);

      final after = DateTime.now().toUtc();
      final state = container.read(settingsControllerProvider);
      expect(state.monthStartDay, 15);
      expect(state.syncedSettingsUpdatedAt, isNotNull);
      expect(state.syncedSettingsUpdatedAt!.isBefore(before), isFalse);
      expect(state.syncedSettingsUpdatedAt!.isAfter(after), isFalse);
      expect(repository.stored, state);
    });

    test('device-local setters leave the sync timestamp untouched', () async {
      final stamp = DateTime.utc(2026, 5, 1, 9);
      final repository = _FakeSettingsRepository(
        AppSettings(syncedSettingsUpdatedAt: stamp),
      );
      final container = await loadedContainer(repository);
      expect(
        container.read(settingsControllerProvider).syncedSettingsUpdatedAt,
        stamp,
      );

      final controller = container.read(settingsControllerProvider.notifier);
      await controller.setThemeMode(ThemeMode.dark);
      await controller.setBackupBeforeSync(enabled: false);
      await controller.setBackupStrategy(BackupStrategy.single);
      await controller.setBackupMaxCount(20);
      await controller.setCustomBackupDir('/tmp/backups');
      await controller.setLocalSyncFolderPath('/tmp/sync');
      await controller.setPreferredSyncProviderId('dropbox');
      await controller.setUiScale(1.25);
      await controller.setWindowSizePreset(DesktopWindowSizePreset.large);

      final state = container.read(settingsControllerProvider);
      expect(state.syncedSettingsUpdatedAt, stamp);
      expect(repository.stored.syncedSettingsUpdatedAt, stamp);
      // The device-local values really did change.
      expect(state.themeMode, ThemeMode.dark);
      expect(state.uiScale, 1.25);
    });

    test('applySyncedSettings adopts remote values and its timestamp',
        () async {
      final repository = _FakeSettingsRepository(const AppSettings());
      final container = await loadedContainer(repository);
      final stamp = DateTime.utc(2026, 6, 1, 8);

      await container
          .read(settingsControllerProvider.notifier)
          .applySyncedSettings(
            SyncedSettings(
                currencyCode: 'GBP', monthStartDay: 25, updatedAt: stamp),
          );

      final state = container.read(settingsControllerProvider);
      expect(state.currencyCode, 'GBP');
      expect(state.monthStartDay, 25);
      expect(state.syncedSettingsUpdatedAt, stamp);
      expect(repository.stored, state);
    });

    test('applySyncedSettings keeps the local stamp when none is given',
        () async {
      final stamp = DateTime.utc(2026, 5, 1, 9);
      final repository = _FakeSettingsRepository(
        AppSettings(syncedSettingsUpdatedAt: stamp),
      );
      final container = await loadedContainer(repository);

      await container
          .read(settingsControllerProvider.notifier)
          .applySyncedSettings(const SyncedSettings(currencyCode: 'JPY'));

      final state = container.read(settingsControllerProvider);
      expect(state.currencyCode, 'JPY');
      expect(state.syncedSettingsUpdatedAt, stamp);
    });

    test('applySyncedSettings rejects an unsupported currency', () async {
      final repository = _FakeSettingsRepository(
        const AppSettings(currencyCode: 'PHP'),
      );
      final container = await loadedContainer(repository);

      await container
          .read(settingsControllerProvider.notifier)
          .applySyncedSettings(const SyncedSettings(currencyCode: 'XYZ'));

      expect(container.read(settingsControllerProvider).currencyCode, 'PHP');
    });

    test('applySyncedSettings clamps an out-of-range month start day',
        () async {
      final repository = _FakeSettingsRepository(const AppSettings());
      final container = await loadedContainer(repository);
      final controller = container.read(settingsControllerProvider.notifier);

      await controller
          .applySyncedSettings(const SyncedSettings(monthStartDay: 99));
      expect(
        container.read(settingsControllerProvider).monthStartDay,
        maxMonthStartDay,
      );

      await controller
          .applySyncedSettings(const SyncedSettings(monthStartDay: 0));
      expect(
        container.read(settingsControllerProvider).monthStartDay,
        minMonthStartDay,
      );
    });

    test('applySyncedSettings leaves the currency when it is absent', () async {
      final repository = _FakeSettingsRepository(
        const AppSettings(currencyCode: 'EUR', monthStartDay: 3),
      );
      final container = await loadedContainer(repository);

      await container
          .read(settingsControllerProvider.notifier)
          .applySyncedSettings(const SyncedSettings(monthStartDay: 10));

      final state = container.read(settingsControllerProvider);
      expect(state.currencyCode, 'EUR');
      expect(state.monthStartDay, 10);
    });
  });
}
