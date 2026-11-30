import 'dart:io';

import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/secure_storage/secure_token_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:budgetious/features/sync/data/remote_csv_store.dart';
import 'package:budgetious/features/sync/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockCsvStore extends Mock implements CsvStore {}

class MockStoragePaths extends Mock implements StoragePaths {}

class MockSecureTokenStore extends Mock implements SecureTokenStore {}

class MockRemoteCsvStore extends Mock implements RemoteCsvStore {}

class MockBackupService extends Mock implements BackupService {}

class _FixedSettingsController extends SettingsController {
  _FixedSettingsController(this.settings);

  final AppSettings settings;

  @override
  AppSettings build() => settings;
}

void main() {
  late MockCsvStore csvStore;
  late MockStoragePaths storagePaths;
  late MockSecureTokenStore tokenStore;
  late MockRemoteCsvStore remoteStore;
  late MockBackupService backupService;

  setUpAll(() {
    registerFallbackValue(BackupStrategy.timestamped);
    registerFallbackValue(File('fallback.csv'));
    registerFallbackValue(const <String>[]);
    registerFallbackValue(const <Map<String, String>>[]);
  });

  setUp(() {
    csvStore = MockCsvStore();
    storagePaths = MockStoragePaths();
    tokenStore = MockSecureTokenStore();
    remoteStore = MockRemoteCsvStore();
    backupService = MockBackupService();

    when(() => tokenStore.readToken(any())).thenAnswer((_) async => 'token');
    when(() => csvStore.readAll(any())).thenAnswer((_) async => const []);
    when(
      () => csvStore.writeAll(any(), any(), any()),
    ).thenAnswer((_) async {});
    when(() => storagePaths.budgetsFile())
        .thenAnswer((_) async => File('/tmp/budgets.csv'));
    when(() => storagePaths.expensesFile())
        .thenAnswer((_) async => File('/tmp/expenses.csv'));
    when(() => storagePaths.categoriesFile())
        .thenAnswer((_) async => File('/tmp/categories.csv'));
    when(() => storagePaths.savingsFile())
        .thenAnswer((_) async => File('/tmp/savings.csv'));
    when(() => storagePaths.goalsFile())
        .thenAnswer((_) async => File('/tmp/goals.csv'));
    when(() => storagePaths.leftoversFile())
        .thenAnswer((_) async => File('/tmp/leftovers.csv'));
    when(() => storagePaths.budgetCreditsFile())
        .thenAnswer((_) async => File('/tmp/budget_credits.csv'));
    when(() => remoteStore.download(any())).thenAnswer((_) async => const []);
    when(
      () => remoteStore.upload(any(), any(), any()),
    ).thenAnswer((_) async {});
    when(
      () => backupService.createSnapshot(
        strategy: any(named: 'strategy'),
        maxCount: any(named: 'maxCount'),
      ),
    ).thenAnswer((_) async => null);
  });

  ProviderContainer buildContainer(AppSettings settings) {
    return ProviderContainer(
      overrides: [
        csvStoreProvider.overrideWithValue(csvStore),
        storagePathsProvider.overrideWithValue(storagePaths),
        secureTokenStoreProvider.overrideWithValue(tokenStore),
        remoteCsvStoreProvider.overrideWithValue(remoteStore),
        backupServiceProvider.overrideWithValue(backupService),
        settingsControllerProvider.overrideWith(
          () => _FixedSettingsController(settings),
        ),
      ],
    );
  }

  test('syncNow snapshots local files before merging when enabled', () async {
    final container = buildContainer(
      const AppSettings(
        backupBeforeSync: true,
        backupStrategy: BackupStrategy.timestamped,
        backupMaxCount: 3,
      ),
    );
    addTearDown(container.dispose);

    await container.read(syncControllerProvider.notifier).syncNow();

    verify(
      () => backupService.createSnapshot(
        strategy: BackupStrategy.timestamped,
        maxCount: 3,
      ),
    ).called(1);
  });

  test('syncNow skips the snapshot when backups are disabled', () async {
    final container = buildContainer(
      const AppSettings(backupBeforeSync: false),
    );
    addTearDown(container.dispose);

    await container.read(syncControllerProvider.notifier).syncNow();

    verifyNever(
      () => backupService.createSnapshot(
        strategy: any(named: 'strategy'),
        maxCount: any(named: 'maxCount'),
      ),
    );
  });

  test('a backup failure still lets the sync proceed', () async {
    when(
      () => backupService.createSnapshot(
        strategy: any(named: 'strategy'),
        maxCount: any(named: 'maxCount'),
      ),
    ).thenThrow(Exception('disk full'));

    final container = buildContainer(const AppSettings());
    addTearDown(container.dispose);

    await container.read(syncControllerProvider.notifier).syncNow();

    verify(() => remoteStore.upload(any(), any(), any())).called(7);
    expect(
      container.read(syncControllerProvider).message,
      contains('Local backup failed'),
    );
  });
}
