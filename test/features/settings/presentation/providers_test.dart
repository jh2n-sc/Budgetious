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

    await container.read(settingsControllerProvider.notifier).setCurrencyCode(
          'JPY',
        );

    expect(container.read(settingsControllerProvider).currencyCode, 'JPY');
    expect(repository.stored.currencyCode, 'JPY');
  });

  test('setThemeMode updates state and persists', () async {
    final repository = _FakeSettingsRepository(const AppSettings());
    final container = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    await container.read(settingsControllerProvider.notifier).setThemeMode(
          ThemeMode.light,
        );

    expect(
        container.read(settingsControllerProvider).themeMode, ThemeMode.light);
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
}
