import 'dart:io';
import 'dart:typed_data';

import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/secure_storage/secure_token_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart'
    show
        budgetCreditsProvider,
        budgetListProvider,
        budgetSummariesProvider,
        categoryListProvider,
        spentByBudgetProvider;
import 'package:budgetious/features/expenses/presentation/providers.dart'
    show
        expenseBudgetLabelsProvider,
        expenseCategoriesProvider,
        expenseListProvider;
import 'package:budgetious/features/goals/presentation/providers.dart'
    show goalForMonthProvider;
import 'package:budgetious/features/savings/presentation/providers.dart'
    show
        availableLeftoverProvider,
        savingsPotsProvider,
        savingsTransactionsProvider;
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:budgetious/features/sync/data/remote_csv_store.dart';
import 'package:budgetious/features/sync/data/sync_bundle_codec.dart';
import 'package:budgetious/features/sync/domain/cloud_provider.dart';
import 'package:budgetious/features/sync/domain/sync_status.dart';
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
    registerFallbackValue(Uint8List(0));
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
    when(() => storagePaths.savingsTransactionsFile())
        .thenAnswer((_) async => File('/tmp/savings_transactions.csv'));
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
    // Default: no remote bundle yet, so the legacy per-file fallback runs.
    when(() => remoteStore.downloadBundle(any())).thenAnswer((_) async => null);
    when(() => remoteStore.uploadBundle(any(), any())).thenAnswer(
      (_) async => const RemoteBundleMetadata(revision: 'rev'),
    );
    when(
      () => backupService.createSnapshot(
        strategy: any(named: 'strategy'),
        maxCount: any(named: 'maxCount'),
      ),
    ).thenAnswer((_) async => null);
  });

  ProviderContainer buildContainer(
    AppSettings settings, {
    List<Override> extraOverrides = const [],
  }) {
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
        ...extraOverrides,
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

    verify(() => remoteStore.uploadBundle(any(), any())).called(1);
    expect(
      container.read(syncControllerProvider).message,
      contains('Local backup failed'),
    );
  });

  test('syncNow invalidates every provider backed by the synced CSVs',
      () async {
    final reads = <String, int>{};
    int bump(String key) {
      reads[key] = (reads[key] ?? 0) + 1;
      return reads[key]!;
    }

    final container = buildContainer(
      const AppSettings(backupBeforeSync: false),
      extraOverrides: [
        expenseListProvider.overrideWith((ref) async {
          bump('expenseList');
          return const [];
        }),
        budgetListProvider.overrideWith((ref) async {
          bump('budgetList');
          return const [];
        }),
        spentByBudgetProvider.overrideWith((ref) async {
          bump('spentByBudget');
          return const {};
        }),
        budgetSummariesProvider.overrideWith((ref) async {
          bump('budgetSummaries');
          return const [];
        }),
        savingsPotsProvider.overrideWith((ref) async {
          bump('savingsPots');
          return const [];
        }),
        availableLeftoverProvider.overrideWith((ref) async {
          bump('availableLeftover');
          return 0.0;
        }),
        goalForMonthProvider.overrideWith((ref, month) async {
          bump('goalForMonth');
          return null;
        }),
        categoryListProvider.overrideWith((ref) async {
          bump('categoryList');
          return const [];
        }),
        expenseCategoriesProvider.overrideWith((ref) async {
          bump('expenseCategories');
          return const [];
        }),
        expenseBudgetLabelsProvider.overrideWith((ref) async {
          bump('expenseBudgetLabels');
          return const {};
        }),
        budgetCreditsProvider.overrideWith((ref) async {
          bump('budgetCredits');
          return const [];
        }),
        savingsTransactionsProvider.overrideWith((ref) async {
          bump('savingsTransactions');
          return const [];
        }),
      ],
    );
    addTearDown(container.dispose);

    Future<void> readAll() async {
      await container.read(expenseListProvider.future);
      await container.read(budgetListProvider.future);
      await container.read(spentByBudgetProvider.future);
      await container.read(budgetSummariesProvider.future);
      await container.read(savingsPotsProvider.future);
      await container.read(availableLeftoverProvider.future);
      await container.read(goalForMonthProvider(DateTime(2024, 1)).future);
      await container.read(categoryListProvider.future);
      await container.read(expenseCategoriesProvider.future);
      await container.read(expenseBudgetLabelsProvider.future);
      await container.read(budgetCreditsProvider.future);
      await container.read(savingsTransactionsProvider.future);
    }

    await readAll();
    expect(reads.values, everyElement(1), reason: 'each provider read once');

    await container.read(syncControllerProvider.notifier).syncNow();
    await readAll();

    expect(
      reads,
      {
        'expenseList': 2,
        'budgetList': 2,
        'spentByBudget': 2,
        'budgetSummaries': 2,
        'savingsPots': 2,
        'availableLeftover': 2,
        'goalForMonth': 2,
        'categoryList': 2,
        'expenseCategories': 2,
        'expenseBudgetLabels': 2,
        'budgetCredits': 2,
        'savingsTransactions': 2,
      },
      reason: 'syncNow must invalidate every CSV-backed provider',
    );
    expect(container.read(syncControllerProvider).status, SyncStatus.synced);
  });

  test('syncOnStartup syncs when only Dropbox has a stored token', () async {
    when(() => tokenStore.readToken(any())).thenAnswer((invocation) async {
      final provider = invocation.positionalArguments.first as String;
      return provider == CloudProvider.dropbox.id ? 'dropbox-token' : null;
    });

    final container = buildContainer(const AppSettings());
    addTearDown(container.dispose);

    expect(
      container.read(selectedCloudProviderProvider),
      CloudProvider.googleDrive,
      reason: 'selection defaults to Google Drive on launch',
    );

    await container.read(syncControllerProvider.notifier).syncOnStartup();

    expect(
      container.read(selectedCloudProviderProvider),
      CloudProvider.dropbox,
    );
    verify(() => remoteStore.uploadBundle(any(), any())).called(1);
    expect(container.read(syncControllerProvider).status, SyncStatus.synced);
  });

  test('syncOnStartup keeps the selected provider when it has a token',
      () async {
    when(() => tokenStore.readToken(any())).thenAnswer((invocation) async {
      final provider = invocation.positionalArguments.first as String;
      return provider == CloudProvider.dropbox.id ? 'dropbox-token' : null;
    });
    when(() => tokenStore.readToken(CloudProvider.googleDrive.id))
        .thenAnswer((_) async => 'drive-token');

    final container = buildContainer(const AppSettings());
    addTearDown(container.dispose);

    await container.read(syncControllerProvider.notifier).syncOnStartup();

    expect(
      container.read(selectedCloudProviderProvider),
      CloudProvider.googleDrive,
    );
    verify(() => remoteStore.uploadBundle(any(), any())).called(1);
  });

  test('syncOnStartup stays offline when no provider is connected', () async {
    when(() => tokenStore.readToken(any())).thenAnswer((_) async => null);

    final container = buildContainer(const AppSettings());
    addTearDown(container.dispose);

    await container.read(syncControllerProvider.notifier).syncOnStartup();

    verifyNever(() => remoteStore.upload(any(), any(), any()));
    expect(container.read(syncControllerProvider).status, SyncStatus.idle);
    expect(
      container.read(selectedCloudProviderProvider),
      CloudProvider.googleDrive,
    );
  });

  test('syncOnStartup swallows sync errors', () async {
    when(() => tokenStore.readToken(any())).thenAnswer((_) async => 'token');
    when(() => remoteStore.download(any()))
        .thenThrow(const OfflineException('no network'));

    final container = buildContainer(const AppSettings());
    addTearDown(container.dispose);

    await expectLater(
      container.read(syncControllerProvider.notifier).syncOnStartup(),
      completes,
    );
  });

  test('syncNow downloads and uploads a single bundle when present', () async {
    const codec = SyncBundleCodec();
    final bundleBytes = codec.encode(
      tables: {
        'budgets.csv': (
          headers: const ['id', 'name', 'updatedAt'],
          rows: [
            {'id': 'b1', 'name': 'Remote', 'updatedAt': '2026-05-01T00:00:00Z'},
          ],
        ),
      },
    );
    when(() => remoteStore.downloadBundle(SyncBundleCodec.bundleFileName))
        .thenAnswer(
      (_) async => RemoteBundleDownload(bytes: bundleBytes),
    );

    final container = buildContainer(
      const AppSettings(backupBeforeSync: false),
    );
    addTearDown(container.dispose);

    await container.read(syncControllerProvider.notifier).syncNow();

    verify(() => remoteStore.downloadBundle(SyncBundleCodec.bundleFileName))
        .called(1);
    verifyNever(() => remoteStore.download(any()));
    verify(
      () => remoteStore.uploadBundle(SyncBundleCodec.bundleFileName, any()),
    ).called(1);
    expect(container.read(syncControllerProvider).status, SyncStatus.synced);
  });

  test('syncNow falls back to legacy per-file CSVs when no bundle exists',
      () async {
    final container = buildContainer(
      const AppSettings(backupBeforeSync: false),
    );
    addTearDown(container.dispose);

    await container.read(syncControllerProvider.notifier).syncNow();

    // downloadBundle default stub returns null, so every table is fetched.
    verify(() => remoteStore.downloadBundle(SyncBundleCodec.bundleFileName))
        .called(1);
    verify(() => remoteStore.download('budgets.csv')).called(1);
    verify(() => remoteStore.download('savings_transactions.csv')).called(1);
    // The merged result is still written back as a single bundle.
    verify(
      () => remoteStore.uploadBundle(SyncBundleCodec.bundleFileName, any()),
    ).called(1);
  });

  test('syncNow includes savings_transactions.csv in the merged bundle',
      () async {
    final written = <String, List<Map<String, String>>>{};
    when(() => csvStore.readAll(any())).thenAnswer((invocation) async {
      final file = invocation.positionalArguments.first as File;
      return [
        {
          'id': 'row-${file.uri.pathSegments.last}',
          'updatedAt': '2026-05-01T00:00:00Z',
        },
      ];
    });

    final container = buildContainer(
      const AppSettings(backupBeforeSync: false),
    );
    addTearDown(container.dispose);

    when(() => remoteStore.uploadBundle(any(), any())).thenAnswer((invocation) {
      final bytes = invocation.positionalArguments[1] as Uint8List;
      final bundle = const SyncBundleCodec().decode(bytes);
      for (final entry in bundle.tables.entries) {
        written[entry.key] = entry.value;
      }
      return Future.value(const RemoteBundleMetadata());
    });

    await container.read(syncControllerProvider.notifier).syncNow();

    expect(written.keys, contains('savings_transactions.csv'));
    expect(written.keys, contains('budget_credits.csv'));
    expect(written.keys.length, 8);
  });
}
