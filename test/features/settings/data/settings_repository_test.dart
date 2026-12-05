import 'package:budgetious/features/settings/data/settings_repository.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('loads defaults when nothing is stored', () async {
    final settings = await SettingsRepository().load();

    expect(settings, const AppSettings());
  });

  test('saves and reloads currency and theme mode', () async {
    final repository = SettingsRepository();

    await repository.save(
      const AppSettings(currencyCode: 'PHP', themeMode: ThemeMode.dark),
    );

    final loaded = await SettingsRepository().load();
    expect(loaded.currencyCode, 'PHP');
    expect(loaded.themeMode, ThemeMode.dark);
  });

  test('falls back to USD for an unsupported stored currency', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsRepository.currencyKey: 'XYZ',
    });

    final settings = await SettingsRepository().load();

    expect(settings.currencyCode, 'USD');
  });

  test('saves and reloads backup preferences', () async {
    final repository = SettingsRepository();

    await repository.save(
      const AppSettings(
        backupBeforeSync: false,
        backupStrategy: BackupStrategy.single,
        backupMaxCount: 10,
      ),
    );

    final loaded = await SettingsRepository().load();
    expect(loaded.backupBeforeSync, isFalse);
    expect(loaded.backupStrategy, BackupStrategy.single);
    expect(loaded.backupMaxCount, 10);
  });

  test('defaults backup preferences when nothing is stored', () async {
    final settings = await SettingsRepository().load();

    expect(settings.backupBeforeSync, isTrue);
    expect(settings.backupStrategy, BackupStrategy.timestamped);
    expect(settings.backupMaxCount, defaultBackupCount);
  });

  test('clamps an out-of-range stored backup count', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsRepository.backupMaxCountKey: 9999,
    });

    final settings = await SettingsRepository().load();

    expect(settings.backupMaxCount, maxBackupCount);
  });

  test('falls back to system for an unknown stored theme mode', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsRepository.themeModeKey: 'sepia',
    });

    final settings = await SettingsRepository().load();

    expect(settings.themeMode, ThemeMode.system);
  });

  test('saves and reloads desktop settings', () async {
    final repository = SettingsRepository();

    await repository.save(
      const AppSettings(
        customBackupDir: '/tmp/backups',
        localSyncFolderPath: '/tmp/sync',
        preferredSyncProviderId: 'dropbox',
        uiScale: 1.25,
        windowSizePreset: DesktopWindowSizePreset.large,
      ),
    );

    final loaded = await SettingsRepository().load();
    expect(loaded.customBackupDir, '/tmp/backups');
    expect(loaded.localSyncFolderPath, '/tmp/sync');
    expect(loaded.preferredSyncProviderId, 'dropbox');
    expect(loaded.uiScale, 1.25);
    expect(loaded.windowSizePreset, DesktopWindowSizePreset.large);
  });

  test('defaults desktop settings when nothing is stored', () async {
    final settings = await SettingsRepository().load();

    expect(settings.customBackupDir, isNull);
    expect(settings.localSyncFolderPath, isNull);
    expect(settings.preferredSyncProviderId, isNull);
    expect(settings.uiScale, defaultUiScale);
    expect(settings.windowSizePreset, DesktopWindowSizePreset.auto);
  });

  test('clearing a nullable path removes the stored key', () async {
    final repository = SettingsRepository();
    await repository.save(
      const AppSettings(
        customBackupDir: '/tmp/backups',
        localSyncFolderPath: '/tmp/sync',
        preferredSyncProviderId: 'dropbox',
      ),
    );

    await repository.save(const AppSettings());

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.containsKey(SettingsRepository.backupDirKey), isFalse);
    expect(
      preferences.containsKey(SettingsRepository.localSyncFolderKey),
      isFalse,
    );
    expect(
        preferences.containsKey(SettingsRepository.syncProviderKey), isFalse);

    final loaded = await SettingsRepository().load();
    expect(loaded.customBackupDir, isNull);
    expect(loaded.localSyncFolderPath, isNull);
    expect(loaded.preferredSyncProviderId, isNull);
  });

  test('empty and whitespace-only paths load as null', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsRepository.backupDirKey: '   ',
      SettingsRepository.localSyncFolderKey: '',
      SettingsRepository.syncProviderKey: '\t',
    });

    final settings = await SettingsRepository().load();

    expect(settings.customBackupDir, isNull);
    expect(settings.localSyncFolderPath, isNull);
    expect(settings.preferredSyncProviderId, isNull);
  });

  test('trims stored paths on load', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsRepository.backupDirKey: '  /tmp/backups  ',
    });

    expect((await SettingsRepository().load()).customBackupDir, '/tmp/backups');
  });

  test('clamps an out-of-range stored UI scale', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsRepository.uiScaleKey: 4.0,
    });

    expect((await SettingsRepository().load()).uiScale, maxUiScale);
  });

  test('falls back to auto for an unknown stored window preset', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsRepository.windowSizePresetKey: 'gigantic',
    });

    expect(
      (await SettingsRepository().load()).windowSizePreset,
      DesktopWindowSizePreset.auto,
    );
  });
}
