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
}
