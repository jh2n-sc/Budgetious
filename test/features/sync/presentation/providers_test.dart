import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/platform/directory_picker.dart';
import 'package:budgetious/core/secure_storage/secure_token_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/core/storage/storage_providers.dart';
import 'package:budgetious/features/budgets/data/budget_repository.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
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
import 'package:budgetious/features/settings/data/settings_repository.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:budgetious/features/sync/data/remote_csv_store.dart';
import 'package:budgetious/features/sync/data/sync_bundle_codec.dart';
import 'package:budgetious/features/sync/data/sync_tables.dart';
import 'package:budgetious/features/sync/domain/cloud_provider.dart';
import 'package:budgetious/features/sync/domain/sync_status.dart';
import 'package:budgetious/features/sync/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockCsvStore extends Mock implements CsvStore {}

class MockStoragePaths extends Mock implements StoragePaths {}

class MockSecureTokenStore extends Mock implements SecureTokenStore {}

class MockRemoteCsvStore extends Mock implements RemoteCsvStore {}

class MockBackupService extends Mock implements BackupService {}

class MockDirectoryPicker extends Mock implements DirectoryPicker {}

/// [StoragePaths] backed by a temp directory instead of `path_provider`.
class _TempStoragePaths extends StoragePaths {
  _TempStoragePaths(this.directory);

  final Directory directory;

  @override
  Future<Directory> dataDir() async => directory;
}

class _FixedSettingsController extends SettingsController {
  _FixedSettingsController(this.settings);

  final AppSettings settings;

  @override
  AppSettings build() => settings;
}

/// [SettingsRepository] whose [load] is controlled by the test, so a sync can
/// run while the real [SettingsController] is still restoring preferences.
class _DelayedSettingsRepository extends SettingsRepository {
  _DelayedSettingsRepository(this.onLoad);

  final Future<AppSettings> Function() onLoad;

  final List<AppSettings> saved = <AppSettings>[];

  @override
  Future<AppSettings> load() => onLoad();

  @override
  Future<void> save(AppSettings settings) async {
    saved.add(settings);
  }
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
    when(() => csvStore.writeAll(any(), any(), any())).thenAnswer((_) async {});
    // Every table is resolved by file name, so one stub covers the registry.
    when(() => storagePaths.fileFor(any())).thenAnswer(
      (invocation) async =>
          File('/tmp/${invocation.positionalArguments.first as String}'),
    );
    when(() => remoteStore.download(any())).thenAnswer((_) async => const []);
    when(() => remoteStore.upload(any(), any(), any()))
        .thenAnswer((_) async {});
    // Default: no remote bundle yet, so the legacy per-file fallback runs.
    when(() => remoteStore.downloadBundle(any())).thenAnswer((_) async => null);
    // Default: the remote never matches the bundle this device uploaded.
    when(() => remoteStore.fetchBundleMetadata(any()))
        .thenAnswer((_) async => null);
    when(() => remoteStore.uploadBundle(any(), any()))
        .thenAnswer((_) async => const RemoteBundleMetadata(revision: 'rev'));
    when(
      () => backupService.createSnapshot(
        strategy: any(named: 'strategy'),
        maxCount: any(named: 'maxCount'),
        settings: any(named: 'settings'),
      ),
    ).thenAnswer((_) async => null);
  });

  ProviderContainer buildContainer(
    AppSettings settings, {
    List<Override> extraOverrides = const [],
    CsvStore? store,
    StoragePaths? paths,
  }) {
    return ProviderContainer(
      overrides: [
        csvStoreProvider.overrideWithValue(store ?? csvStore),
        storagePathsProvider.overrideWithValue(paths ?? storagePaths),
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
        settings: any(named: 'settings'),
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
        settings: any(named: 'settings'),
      ),
    );
  });

  test('a backup failure still lets the sync proceed', () async {
    when(
      () => backupService.createSnapshot(
        strategy: any(named: 'strategy'),
        maxCount: any(named: 'maxCount'),
        settings: any(named: 'settings'),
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

  test('syncNow refreshes every provider backed by the synced CSVs', () async {
    final reads = <String, int>{};
    int bump(String key) {
      reads[key] = (reads[key] ?? 0) + 1;
      return reads[key]!;
    }

    // Each reader below watches `dataRevisionProvider` exactly as the real
    // providers do, so a single sync bump must re-run all twelve.
    final container = buildContainer(
      const AppSettings(backupBeforeSync: false),
      extraOverrides: [
        expenseListProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
          bump('expenseList');
          return const [];
        }),
        budgetListProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
          bump('budgetList');
          return const [];
        }),
        spentByBudgetProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
          bump('spentByBudget');
          return const {};
        }),
        budgetSummariesProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
          bump('budgetSummaries');
          return const [];
        }),
        savingsPotsProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
          bump('savingsPots');
          return const [];
        }),
        availableLeftoverProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
          bump('availableLeftover');
          return 0.0;
        }),
        goalForMonthProvider.overrideWith((ref, month) async {
          ref.watch(dataRevisionProvider);
          bump('goalForMonth');
          return null;
        }),
        categoryListProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
          bump('categoryList');
          return const [];
        }),
        expenseCategoriesProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
          bump('expenseCategories');
          return const [];
        }),
        expenseBudgetLabelsProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
          bump('expenseBudgetLabels');
          return const {};
        }),
        budgetCreditsProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
          bump('budgetCredits');
          return const [];
        }),
        savingsTransactionsProvider.overrideWith((ref) async {
          ref.watch(dataRevisionProvider);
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
        reason: 'syncNow must invalidate every CSV-backed provider');
    expect(container.read(syncControllerProvider).status, SyncStatus.synced);
  });

  test(
    'a second syncNow skips the download when the remote is unchanged',
    () async {
      final container = buildContainer(
        const AppSettings(backupBeforeSync: false),
      );
      addTearDown(container.dispose);

      await container.read(syncControllerProvider.notifier).syncNow();
      verify(() => remoteStore.downloadBundle(SyncBundleCodec.bundleFileName))
          .called(1);
      verify(() => remoteStore.uploadBundle(any(), any())).called(1);

      // The remote now reports the metadata this device wrote last.
      when(() => remoteStore.fetchBundleMetadata(any())).thenAnswer(
        (_) async => const RemoteBundleMetadata(revision: 'rev'),
      );

      await container.read(syncControllerProvider.notifier).syncNow();

      verifyNever(() => remoteStore.downloadBundle(any()));
      verify(() => remoteStore.uploadBundle(any(), any())).called(1);
      expect(container.read(syncControllerProvider).status, SyncStatus.synced);
    },
  );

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

  test(
    'syncOnStartup keeps the selected provider when it has a token',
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
    },
  );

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
        .thenAnswer((_) async => RemoteBundleDownload(bytes: bundleBytes));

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

  test(
    'syncNow falls back to legacy per-file CSVs when no bundle exists',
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
    },
  );

  test(
    'syncNow includes savings_transactions.csv in the merged bundle',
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

      when(() => remoteStore.uploadBundle(any(), any()))
          .thenAnswer((invocation) {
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
      expect(written.keys.length, 9);
      expect(written.keys, contains(deletedRecordsFileName));
    },
  );

  group('local folder sync', () {
    late Directory root;
    late Directory syncDir;
    late Directory dataDir;
    late _TempStoragePaths tempPaths;
    late CsvStore realStore;
    late MockDirectoryPicker picker;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      root = await Directory.systemTemp.createTemp('local_folder_sync_');
      syncDir = Directory('${root.path}/remote')..createSync();
      dataDir = Directory('${root.path}/data')..createSync();
      tempPaths = _TempStoragePaths(dataDir);
      realStore = CsvStore();
      picker = MockDirectoryPicker();
    });

    tearDown(() async {
      if (await root.exists()) {
        await root.delete(recursive: true);
      }
    });

    /// A container with the *real* `LocalFolderSyncStore`, settings controller
    /// and CSV store, so the folder round-trip is exercised end to end.
    ProviderContainer buildLocalContainer() {
      return ProviderContainer(
        overrides: [
          csvStoreProvider.overrideWithValue(realStore),
          storagePathsProvider.overrideWithValue(tempPaths),
          secureTokenStoreProvider.overrideWithValue(tokenStore),
          backupServiceProvider.overrideWithValue(backupService),
          settingsRepositoryProvider.overrideWithValue(SettingsRepository()),
          directoryPickerProvider.overrideWithValue(picker),
        ],
      );
    }

    void stubPicker(String? path) {
      when(
        () => picker.pickDirectory(
          dialogTitle: any(named: 'dialogTitle'),
          initialDirectory: any(named: 'initialDirectory'),
        ),
      ).thenAnswer((_) async => path);
    }

    File bundleFile() =>
        File('${syncDir.path}/${SyncBundleCodec.bundleFileName}');

    test(
      'syncNow merges into the picked folder without any OAuth token',
      () async {
        // No stored token at all: a local folder must not need one.
        when(() => tokenStore.readToken(any())).thenAnswer((_) async => null);

        await realStore.writeAll(
          File('${dataDir.path}/budgets.csv'),
          CsvSchema.budgetColumns,
          [
            {
              'id': 'b1',
              'name': 'Local',
              'updatedAt': '2020-01-02T00:00:00.000Z',
            },
          ],
        );
        final remoteBytes = const SyncBundleCodec().encode(
          tables: {
            'budgets.csv': (
              headers: CsvSchema.budgetColumns,
              rows: [
                {
                  'id': 'b2',
                  'name': 'Remote',
                  'updatedAt': '2020-01-03T00:00:00.000Z',
                },
              ],
            ),
          },
        );
        await bundleFile().writeAsBytes(remoteBytes);

        final container = buildLocalContainer();
        addTearDown(container.dispose);
        await container
            .read(settingsControllerProvider.notifier)
            .setLocalSyncFolderPath(syncDir.path);
        container.read(selectedCloudProviderProvider.notifier).state =
            CloudProvider.localFolder;

        await container.read(syncControllerProvider.notifier).syncNow();

        final state = container.read(syncControllerProvider);
        expect(state.status, SyncStatus.synced);
        expect(
          await realStore.readAll(File('${dataDir.path}/budgets.csv')),
          hasLength(2),
          reason: 'the remote row is merged into the local CSV',
        );
        verifyNever(() => tokenStore.readToken(any()));

        final uploaded = const SyncBundleCodec().decode(
          await bundleFile().readAsBytes(),
        );
        expect(
          uploaded.tables['budgets.csv']!.map((row) => row['id']),
          containsAll(<String>['b1', 'b2']),
        );
      },
    );

    test('syncNow without a folder stays offline with a hint', () async {
      final container = buildLocalContainer();
      addTearDown(container.dispose);
      container.read(selectedCloudProviderProvider.notifier).state =
          CloudProvider.localFolder;

      await container.read(syncControllerProvider.notifier).syncNow();

      final state = container.read(syncControllerProvider);
      expect(state.status, SyncStatus.offline);
      expect(state.message, 'Choose a local sync folder before syncing.');
      expect(await bundleFile().exists(), isFalse);
    });

    test(
      'connectLocalFolder persists the picked folder and selects it',
      () async {
        stubPicker(syncDir.path);
        final container = buildLocalContainer();
        addTearDown(container.dispose);

        await container
            .read(syncControllerProvider.notifier)
            .connectLocalFolder();

        final settings = container.read(settingsControllerProvider);
        expect(settings.localSyncFolderPath, syncDir.path);
        expect(settings.preferredSyncProviderId, CloudProvider.localFolder.id);
        expect(
          container.read(selectedCloudProviderProvider),
          CloudProvider.localFolder,
        );
        expect(
          container.read(syncControllerProvider).message,
          'Connected to local folder.',
        );
        expect(
          await container.read(
            cloudConnectionProvider(CloudProvider.localFolder).future,
          ),
          isTrue,
        );
        verify(
          () => picker.pickDirectory(
            dialogTitle: 'Choose sync folder',
            initialDirectory: null,
          ),
        ).called(1);
      },
    );

    test(
      'connectLocalFolder does nothing when the picker is cancelled',
      () async {
        stubPicker(null);
        final container = buildLocalContainer();
        addTearDown(container.dispose);

        await container
            .read(syncControllerProvider.notifier)
            .connectLocalFolder();

        expect(
          container.read(settingsControllerProvider).localSyncFolderPath,
          isNull,
        );
        expect(
          container.read(settingsControllerProvider).preferredSyncProviderId,
          isNull,
        );
        expect(
          container.read(selectedCloudProviderProvider),
          CloudProvider.googleDrive,
        );
        expect(container.read(syncControllerProvider).message, isNull);
        expect(container.read(syncControllerProvider).status, SyncStatus.idle);
      },
    );

    test('connect() delegates to the local folder flow', () async {
      stubPicker(syncDir.path);
      final container = buildLocalContainer();
      addTearDown(container.dispose);

      await container
          .read(syncControllerProvider.notifier)
          .connect(CloudProvider.localFolder);

      expect(
        container.read(settingsControllerProvider).localSyncFolderPath,
        syncDir.path,
      );
      expect(
        container.read(selectedCloudProviderProvider),
        CloudProvider.localFolder,
      );
    });

    test('disconnectLocalFolder clears the folder without an error', () async {
      final container = buildLocalContainer();
      addTearDown(container.dispose);
      await container
          .read(settingsControllerProvider.notifier)
          .setLocalSyncFolderPath(syncDir.path);
      container.read(selectedCloudProviderProvider.notifier).state =
          CloudProvider.localFolder;

      await container
          .read(syncControllerProvider.notifier)
          .disconnectLocalFolder();

      expect(
        container.read(settingsControllerProvider).localSyncFolderPath,
        isNull,
      );
      final state = container.read(syncControllerProvider);
      expect(state.status, SyncStatus.idle);
      expect(state.message, isNull);
      expect(
        await container.read(
          cloudConnectionProvider(CloudProvider.localFolder).future,
        ),
        isFalse,
      );
    });

    test(
      'syncOnStartup prefers the persisted local folder over a token',
      () async {
        // Google Drive would also be connected, yet the stored preference wins.
        when(() => tokenStore.readToken(any()))
            .thenAnswer((_) async => 'drive-token');

        final container = buildLocalContainer();
        addTearDown(container.dispose);
        final settings = container.read(settingsControllerProvider.notifier);
        await settings.setLocalSyncFolderPath(syncDir.path);
        await settings.setPreferredSyncProviderId(CloudProvider.localFolder.id);

        await container.read(syncControllerProvider.notifier).syncOnStartup();

        expect(
          container.read(selectedCloudProviderProvider),
          CloudProvider.localFolder,
        );
        expect(
          container.read(syncControllerProvider).status,
          SyncStatus.synced,
        );
        expect(await bundleFile().exists(), isTrue);
      },
    );
  });

  group('sync tombstones', () {
    late Directory tempDir;
    late _TempStoragePaths tempPaths;
    late CsvStore realStore;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('sync_tombstone_test_');
      tempPaths = _TempStoragePaths(tempDir);
      realStore = CsvStore();
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Budget budget({String id = 'b1', DateTime? updatedAt}) => Budget(
          id: id,
          name: 'Food',
          categoryId: 'cat-1',
          amount: 100,
          periodStart: DateTime.utc(2020, 1, 1),
          periodEnd: DateTime.utc(2020, 1, 31),
          createdAt: DateTime.utc(2020, 1, 1),
          updatedAt: updatedAt ?? DateTime.utc(2020, 1, 2),
        );

    Future<List<Map<String, String>>> readTable(String fileName) =>
        realStore.readAll(File('${tempDir.path}/$fileName'));

    Future<void> writeTable(
      String fileName,
      List<String> headers,
      List<Map<String, String>> rows,
    ) =>
        realStore.writeAll(File('${tempDir.path}/$fileName'), headers, rows);

    ProviderContainer buildRealContainer() => buildContainer(
          const AppSettings(backupBeforeSync: false),
          store: realStore,
          paths: tempPaths,
        );

    void stubRemoteBundle(
      Map<String, ({List<String> headers, List<Map<String, String>> rows})>
          tables,
    ) {
      final bytes = const SyncBundleCodec().encode(tables: tables);
      when(() => remoteStore.downloadBundle(SyncBundleCodec.bundleFileName))
          .thenAnswer((_) async => RemoteBundleDownload(bytes: bytes));
    }

    Map<String, List<Map<String, String>>> captureUpload() {
      final uploaded = <String, List<Map<String, String>>>{};
      when(() => remoteStore.uploadBundle(any(), any()))
          .thenAnswer((invocation) async {
        final bytes = invocation.positionalArguments[1] as Uint8List;
        final bundle = const SyncBundleCodec().decode(bytes);
        uploaded
          ..clear()
          ..addAll(bundle.tables);
        return const RemoteBundleMetadata(revision: 'rev');
      });
      return uploaded;
    }

    test(
      'a deleted budget stays deleted and is stripped from the upload',
      () async {
        final repository = BudgetRepository(store: realStore, paths: tempPaths);
        await repository.saveBudget(budget());
        await repository.deleteBudget('b1');
        expect(await readTable('budgets.csv'), isEmpty);

        // The remote bundle still holds the budget that was just deleted.
        stubRemoteBundle({
          'budgets.csv': (
            headers: CsvSchema.budgetColumns,
            rows: [
              {
                'id': 'b1',
                'name': 'Food',
                'updatedAt': '2020-01-02T00:00:00.000Z',
              },
            ],
          ),
        });
        final uploaded = captureUpload();

        final container = buildRealContainer();
        addTearDown(container.dispose);
        await container.read(syncControllerProvider.notifier).syncNow();

        expect(
          await readTable('budgets.csv'),
          isEmpty,
          reason: 'the sync must not resurrect a deleted budget',
        );
        expect(uploaded['budgets.csv'], isEmpty);
        final tombstones = await readTable(deletedRecordsFileName);
        expect(tombstones.map((row) => row['id']), contains('budgets.csv:b1'));
        expect(uploaded[deletedRecordsFileName], isNotEmpty);
        expect(
          container.read(syncControllerProvider).status,
          SyncStatus.synced,
        );
      },
    );

    test('a remote tombstone deletes an older local budget', () async {
      await writeTable('budgets.csv', CsvSchema.budgetColumns, [
        {'id': 'b1', 'name': 'Stale', 'updatedAt': '2020-01-02T00:00:00.000Z'},
      ]);
      stubRemoteBundle({
        'budgets.csv': (
          headers: CsvSchema.budgetColumns,
          rows: [
            {
              'id': 'b1',
              'name': 'Stale',
              'updatedAt': '2020-01-02T00:00:00.000Z',
            },
          ],
        ),
        deletedRecordsFileName: (
          headers: CsvSchema.deletedRecordColumns,
          rows: [
            {
              'id': 'budgets.csv:b1',
              'tableName': 'budgets.csv',
              'recordId': 'b1',
              'updatedAt': '2021-01-01T00:00:00.000Z',
            },
          ],
        ),
      });
      final uploaded = captureUpload();

      final container = buildRealContainer();
      addTearDown(container.dispose);
      await container.read(syncControllerProvider.notifier).syncNow();

      expect(await readTable('budgets.csv'), isEmpty);
      expect(uploaded['budgets.csv'], isEmpty);
      expect(
        await readTable(deletedRecordsFileName),
        hasLength(1),
        reason: 'the remote tombstone is merged into the local file',
      );
    });

    test('an edit newer than the tombstone survives', () async {
      await writeTable('budgets.csv', CsvSchema.budgetColumns, [
        {
          'id': 'b1',
          'name': 'Renamed',
          'updatedAt': '2022-01-01T00:00:00.000Z',
        },
      ]);
      stubRemoteBundle({
        deletedRecordsFileName: (
          headers: CsvSchema.deletedRecordColumns,
          rows: [
            {
              'id': 'budgets.csv:b1',
              'tableName': 'budgets.csv',
              'recordId': 'b1',
              'updatedAt': '2021-01-01T00:00:00.000Z',
            },
          ],
        ),
      });

      final container = buildRealContainer();
      addTearDown(container.dispose);
      await container.read(syncControllerProvider.notifier).syncNow();

      final budgets = await readTable('budgets.csv');
      expect(budgets, hasLength(1));
      expect(budgets.single['name'], 'Renamed');
    });

    test('a delete is not reported as a conflict', () async {
      await writeTable('budgets.csv', CsvSchema.budgetColumns, [
        {'id': 'b1', 'name': 'Local', 'updatedAt': '2020-01-02T00:00:00.000Z'},
      ]);
      stubRemoteBundle({
        'budgets.csv': (
          headers: CsvSchema.budgetColumns,
          rows: [
            {
              'id': 'b1',
              'name': 'Remote',
              'updatedAt': '2020-01-03T00:00:00.000Z',
            },
          ],
        ),
      });
      await writeTable(deletedRecordsFileName, CsvSchema.deletedRecordColumns, [
        {
          'id': 'budgets.csv:b1',
          'tableName': 'budgets.csv',
          'recordId': 'b1',
          'updatedAt': '2021-01-01T00:00:00.000Z',
        },
      ]);
      captureUpload();

      final container = buildRealContainer();
      addTearDown(container.dispose);
      await container.read(syncControllerProvider.notifier).syncNow();

      final state = container.read(syncControllerProvider);
      expect(state.conflicts, isEmpty);
      expect(state.message, isNull);
      expect(await readTable('budgets.csv'), isEmpty);
    });
  });

  // Currency and month start day travel with the bundle; everything else in
  // [AppSettings] stays device-local and must survive a merge untouched.
  group('synced settings', () {
    late Directory tempDir;
    late _TempStoragePaths tempPaths;
    late CsvStore realStore;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('sync_settings_test_');
      tempPaths = _TempStoragePaths(tempDir);
      realStore = CsvStore();
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    void stubRemoteBundle({SyncedSettings? settings}) {
      final bytes = const SyncBundleCodec().encode(
        tables: const {},
        settings: settings,
      );
      when(() => remoteStore.downloadBundle(SyncBundleCodec.bundleFileName))
          .thenAnswer((_) async => RemoteBundleDownload(bytes: bytes));
    }

    /// The settings every upload carries, in upload order.
    List<SyncedSettings?> captureUploads() {
      final uploaded = <SyncedSettings?>[];
      when(() => remoteStore.uploadBundle(any(), any()))
          .thenAnswer((invocation) async {
        final bytes = invocation.positionalArguments[1] as Uint8List;
        uploaded.add(const SyncBundleCodec().decode(bytes).settings);
        return const RemoteBundleMetadata(revision: 'rev');
      });
      return uploaded;
    }

    /// A container with the **real** [SettingsController] over a temp CSV
    /// store, so a merge is both published and persisted through the fake
    /// [SettingsRepository].
    ProviderContainer buildSettingsContainer(
      _DelayedSettingsRepository repository,
    ) {
      return ProviderContainer(
        overrides: [
          csvStoreProvider.overrideWithValue(realStore),
          storagePathsProvider.overrideWithValue(tempPaths),
          secureTokenStoreProvider.overrideWithValue(tokenStore),
          remoteCsvStoreProvider.overrideWithValue(remoteStore),
          backupServiceProvider.overrideWithValue(backupService),
          settingsRepositoryProvider.overrideWithValue(repository),
        ],
      );
    }

    test('syncNow uploads currencyCode and monthStartDay in the manifest',
        () async {
      final uploads = captureUploads();
      final container = buildSettingsContainer(
        _DelayedSettingsRepository(
          () async => const AppSettings(currencyCode: 'PHP', monthStartDay: 15),
        ),
      );
      addTearDown(container.dispose);

      await container.read(syncControllerProvider.notifier).syncNow();

      expect(uploads, hasLength(1));
      expect(uploads.single?.currencyCode, 'PHP');
      expect(uploads.single?.monthStartDay, 15);
    });

    test('a fresh device adopts the remote synced settings', () async {
      stubRemoteBundle(
        settings: SyncedSettings(
          currencyCode: 'PHP',
          monthStartDay: 15,
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      );
      final uploads = captureUploads();
      final repository = _DelayedSettingsRepository(
        () async => const AppSettings(),
      );
      final container = buildSettingsContainer(repository);
      addTearDown(container.dispose);

      final before = container.read(settingsControllerProvider);
      expect(before.currencyCode, 'USD');
      expect(before.monthStartDay, 1);
      expect(before.syncedSettingsUpdatedAt, isNull);

      await container.read(syncControllerProvider.notifier).syncNow();

      final adopted = container.read(settingsControllerProvider);
      expect(adopted.currencyCode, 'PHP');
      expect(adopted.monthStartDay, 15);
      expect(adopted.syncedSettingsUpdatedAt, DateTime.utc(2026, 1, 1));
      expect(repository.saved.last.currencyCode, 'PHP');
      expect(repository.saved.last.monthStartDay, 15);
      expect(
        uploads.single?.currencyCode,
        'PHP',
        reason: 'the merge is uploaded, not the stale local value',
      );
    });

    test('newer remote settings overwrite older local settings', () async {
      stubRemoteBundle(
        settings: SyncedSettings(
          currencyCode: 'PHP',
          monthStartDay: 15,
          updatedAt: DateTime.utc(2026, 6, 1),
        ),
      );
      final uploads = captureUploads();
      final repository = _DelayedSettingsRepository(
        () async => AppSettings(
          currencyCode: 'EUR',
          monthStartDay: 5,
          syncedSettingsUpdatedAt: DateTime.utc(2026, 1, 1),
        ),
      );
      final container = buildSettingsContainer(repository);
      addTearDown(container.dispose);

      await container.read(syncControllerProvider.notifier).syncNow();

      final settings = container.read(settingsControllerProvider);
      expect(settings.currencyCode, 'PHP');
      expect(settings.monthStartDay, 15);
      expect(repository.saved.last.currencyCode, 'PHP');
      expect(uploads.single?.currencyCode, 'PHP');
    });

    test('newer local settings win and are uploaded', () async {
      stubRemoteBundle(
        settings: SyncedSettings(
          currencyCode: 'PHP',
          monthStartDay: 15,
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      );
      final uploads = captureUploads();
      final localUpdatedAt = DateTime.utc(2026, 6, 1);
      final repository = _DelayedSettingsRepository(
        () async => AppSettings(
          currencyCode: 'EUR',
          monthStartDay: 5,
          syncedSettingsUpdatedAt: localUpdatedAt,
        ),
      );
      final container = buildSettingsContainer(repository);
      addTearDown(container.dispose);

      await container.read(syncControllerProvider.notifier).syncNow();

      final settings = container.read(settingsControllerProvider);
      expect(settings.currencyCode, 'EUR');
      expect(settings.monthStartDay, 5);
      expect(
        repository.saved,
        isEmpty,
        reason: 'an unchanged local value is never re-persisted',
      );
      expect(uploads.single?.currencyCode, 'EUR');
      expect(uploads.single?.monthStartDay, 5);
      expect(uploads.single?.updatedAt, localUpdatedAt);
    });

    test('device-local settings are never overwritten by a sync', () async {
      stubRemoteBundle(
        settings: SyncedSettings(
          currencyCode: 'PHP',
          monthStartDay: 15,
          updatedAt: DateTime.utc(2026, 6, 1),
        ),
      );
      captureUploads();
      final repository = _DelayedSettingsRepository(
        () async => const AppSettings(
          currencyCode: 'EUR',
          monthStartDay: 5,
          themeMode: ThemeMode.dark,
          backupBeforeSync: false,
          backupStrategy: BackupStrategy.single,
          windowSizePreset: DesktopWindowSizePreset.large,
        ),
      );
      final container = buildSettingsContainer(repository);
      addTearDown(container.dispose);

      await container.read(syncControllerProvider.notifier).syncNow();

      final settings = container.read(settingsControllerProvider);
      expect(settings.currencyCode, 'PHP', reason: 'synced fields do merge');
      expect(settings.monthStartDay, 15);
      expect(settings.themeMode, ThemeMode.dark);
      expect(settings.backupBeforeSync, isFalse);
      expect(settings.backupStrategy, BackupStrategy.single);
      expect(settings.windowSizePreset, DesktopWindowSizePreset.large);

      final saved = repository.saved.last;
      expect(saved.themeMode, ThemeMode.dark);
      expect(saved.backupBeforeSync, isFalse);
      expect(saved.windowSizePreset, DesktopWindowSizePreset.large);
    });
  });

  // The real [SettingsController] returns its defaults from `build()` and
  // restores the persisted values asynchronously. A sync that starts before
  // that restore finishes therefore sees `backupBeforeSync == true` even when
  // the user turned pre-sync backups off, and snapshots anyway.
  group('backupBeforeSync async settings restore', () {
    /// A container wired with the **real** `SettingsController`, so the
    /// pending restore is exercised. Only the repository is faked.
    ProviderContainer buildAsyncSettingsContainer(
      _DelayedSettingsRepository repository,
    ) {
      return ProviderContainer(
        overrides: [
          csvStoreProvider.overrideWithValue(csvStore),
          storagePathsProvider.overrideWithValue(storagePaths),
          secureTokenStoreProvider.overrideWithValue(tokenStore),
          remoteCsvStoreProvider.overrideWithValue(remoteStore),
          backupServiceProvider.overrideWithValue(backupService),
          settingsRepositoryProvider.overrideWithValue(repository),
        ],
      );
    }

    test(
        'syncOnStartup skips snapshot when persisted backupBeforeSync is false '
        'while load is pending', () async {
      final completer = Completer<AppSettings>();
      final container = buildAsyncSettingsContainer(
        _DelayedSettingsRepository(() => completer.future),
      );
      addTearDown(container.dispose);

      final syncFuture =
          container.read(syncControllerProvider.notifier).syncOnStartup();

      // Let the startup sync reach its pre-sync backup step while the settings
      // restore is still pending, then finish the restore with backups off.
      await Future<void>.delayed(const Duration(milliseconds: 10));
      completer.complete(const AppSettings(backupBeforeSync: false));
      await syncFuture;

      verifyNever(
        () => backupService.createSnapshot(
          strategy: any(named: 'strategy'),
          maxCount: any(named: 'maxCount'),
          settings: any(named: 'settings'),
        ),
      );
      expect(container.read(syncControllerProvider).status, SyncStatus.synced);
    });

    test(
      'syncNow skips snapshot when persisted backupBeforeSync is false while '
      'load is pending',
      () async {
        final completer = Completer<AppSettings>();
        final container = buildAsyncSettingsContainer(
          _DelayedSettingsRepository(() => completer.future),
        );
        addTearDown(container.dispose);

        final syncFuture =
            container.read(syncControllerProvider.notifier).syncNow();

        await Future<void>.delayed(const Duration(milliseconds: 10));
        completer.complete(const AppSettings(backupBeforeSync: false));
        await syncFuture;

        verifyNever(
          () => backupService.createSnapshot(
            strategy: any(named: 'strategy'),
            maxCount: any(named: 'maxCount'),
            settings: any(named: 'settings'),
          ),
        );
        expect(
          container.read(syncControllerProvider).status,
          SyncStatus.synced,
        );
      },
    );

    test(
        'syncOnStartup uses persisted backup strategy and maxCount once load '
        'completes', () async {
      final completer = Completer<AppSettings>();
      final container = buildAsyncSettingsContainer(
        _DelayedSettingsRepository(() => completer.future),
      );
      addTearDown(container.dispose);

      final syncFuture =
          container.read(syncControllerProvider.notifier).syncOnStartup();

      await Future<void>.delayed(const Duration(milliseconds: 10));
      completer.complete(
        const AppSettings(
          backupBeforeSync: true,
          backupStrategy: BackupStrategy.single,
          backupMaxCount: 1,
        ),
      );
      await syncFuture;

      verify(
        () => backupService.createSnapshot(
          strategy: BackupStrategy.single,
          maxCount: 1,
          settings: any(named: 'settings'),
        ),
      ).called(1);
    });

    test(
        'disabling backupBeforeSync mid-session skips snapshot on subsequent '
        'syncNow', () async {
      final repository = _DelayedSettingsRepository(
        () async => const AppSettings(backupBeforeSync: true),
      );
      final container = buildAsyncSettingsContainer(repository);
      addTearDown(container.dispose);

      // Recorded snapshot attempts let the test count them across two syncs.
      final snapshots = <({BackupStrategy strategy, int maxCount})>[];
      when(
        () => backupService.createSnapshot(
          strategy: any(named: 'strategy'),
          maxCount: any(named: 'maxCount'),
          settings: any(named: 'settings'),
        ),
      ).thenAnswer((invocation) async {
        snapshots.add((
          strategy: invocation.namedArguments[#strategy] as BackupStrategy,
          maxCount: invocation.namedArguments[#maxCount] as int,
        ));
        return null;
      });

      // Reading the controller starts the restore; give it a turn to land so
      // the first sync runs with the persisted (backup-enabled) settings.
      expect(
        container.read(settingsControllerProvider).backupBeforeSync,
        isTrue,
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(settingsControllerProvider).backupBeforeSync,
        isTrue,
      );

      await container.read(syncControllerProvider.notifier).syncNow();
      expect(snapshots, hasLength(1), reason: 'the first sync snapshots');

      await container
          .read(settingsControllerProvider.notifier)
          .setBackupBeforeSync(enabled: false);
      expect(repository.saved.last.backupBeforeSync, isFalse);

      await container.read(syncControllerProvider.notifier).syncNow();

      // A second snapshot would make mocktail report two calls here.
      verify(
        () => backupService.createSnapshot(
          strategy: any(named: 'strategy'),
          maxCount: any(named: 'maxCount'),
          settings: any(named: 'settings'),
        ),
      ).called(1);
      expect(
        snapshots,
        hasLength(1),
        reason: 'the second sync must not snapshot',
      );
    });
  });
}
