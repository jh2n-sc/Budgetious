import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/secure_storage/secure_token_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/data/budget_csv_service.dart';
import 'package:budgetious/features/budgets/data/budget_repository.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/goals/presentation/providers.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/csv_archive_service.dart';
import '../data/dropbox_client.dart';
import '../data/google_drive_client.dart';
import '../data/oauth_flow.dart';
import '../data/oauth_session.dart';
import '../data/remote_csv_store.dart';
import '../domain/cloud_provider.dart';
import '../domain/sync_engine.dart';
import '../domain/sync_status.dart';

/// Cloud-sync state. Deliberately separate from any local budget/expense
/// provider so enabling sync never changes offline behaviour.
class SyncState {
  const SyncState({
    this.status = SyncStatus.idle,
    this.lastSyncedAt,
    this.message,
    this.conflicts = const [],
  });

  final SyncStatus status;
  final DateTime? lastSyncedAt;
  final String? message;
  final List<SyncConflict> conflicts;

  SyncState copyWith({
    SyncStatus? status,
    DateTime? lastSyncedAt,
    String? message,
    List<SyncConflict>? conflicts,
    bool clearMessage = false,
  }) {
    return SyncState(
      status: status ?? this.status,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      message: clearMessage ? null : (message ?? this.message),
      conflicts: conflicts ?? this.conflicts,
    );
  }
}

final secureTokenStoreProvider = Provider<SecureTokenStore>(
  (ref) => SecureTokenStore(),
);

final csvStoreProvider = Provider<CsvStore>((ref) => CsvStore());

final storagePathsProvider = Provider<StoragePaths>((ref) => StoragePaths());

final syncEngineProvider = Provider<SyncEngine>((ref) => const SyncEngine());

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(storagePaths: ref.watch(storagePathsProvider)),
);

final syncCsvArchiveServiceProvider = Provider<SyncCsvArchiveService>((ref) {
  return SyncCsvArchiveService(
    paths: ref.watch(storagePathsProvider),
    store: ref.watch(csvStoreProvider),
    budgetCsv: BudgetCsvService(paths: ref.watch(storagePathsProvider)),
    budgets: BudgetRepository(
      store: ref.watch(csvStoreProvider),
      paths: ref.watch(storagePathsProvider),
    ),
  );
});

/// The cloud provider the user picked in the settings panel.
final selectedCloudProviderProvider = StateProvider<CloudProvider>(
  (ref) => CloudProvider.googleDrive,
);

final oauthFlowProvider = Provider<OAuthFlow>((ref) => OAuthFlow());

/// Per-provider OAuth session that stores and refreshes tokens securely.
final oauthSessionProvider = Provider.family<OAuthSession, CloudProvider>(
  (ref, provider) {
    return OAuthSession(
      provider: provider,
      store: ref.watch(secureTokenStoreProvider),
      flow: ref.watch(oauthFlowProvider),
    );
  },
);

RemoteCsvStore buildRemoteCsvStore(
  CloudProvider provider,
  OAuthSession session,
) {
  return switch (provider) {
    CloudProvider.googleDrive => GoogleDriveClient(session: session),
    CloudProvider.dropbox => DropboxClient(session: session),
  };
}

/// The active remote store, selected by [selectedCloudProviderProvider].
///
/// UI and providers depend on this vendor-neutral interface only.
final remoteCsvStoreProvider = Provider<RemoteCsvStore>((ref) {
  final provider = ref.watch(selectedCloudProviderProvider);
  return buildRemoteCsvStore(
      provider, ref.watch(oauthSessionProvider(provider)));
});

/// Whether each cloud provider currently has a stored OAuth token.
///
/// Reads token presence from [SecureTokenStore] so the vendor-neutral
/// [RemoteCsvStore] interface stays limited to download/upload.
final cloudConnectionProvider = FutureProvider.family<bool, CloudProvider>(
  (ref, provider) async {
    return ref.watch(oauthSessionProvider(provider)).isConnected();
  },
);

class SyncController extends Notifier<SyncState> {
  bool _connecting = false;

  static const List<_SyncTarget> _targets = [
    _SyncTarget('budgets.csv', CsvSchema.budgetColumns),
    _SyncTarget('expenses.csv', CsvSchema.expenseColumns),
    _SyncTarget('categories.csv', CsvSchema.categoryColumns),
    _SyncTarget('savings.csv', CsvSchema.savingsColumns),
    _SyncTarget('goals.csv', CsvSchema.goalColumns),
    _SyncTarget('leftovers.csv', CsvSchema.leftoverColumns),
    _SyncTarget('budget_credits.csv', CsvSchema.budgetCreditColumns),
  ];

  @override
  SyncState build() => const SyncState();

  SyncStatus get status => state.status;

  Future<void> connect(CloudProvider provider) async {
    if (_connecting) {
      return;
    }
    _connecting = true;
    ref.read(selectedCloudProviderProvider.notifier).state = provider;
    final session = ref.read(oauthSessionProvider(provider));
    try {
      final connected = await session.connect();
      state = state.copyWith(
        status: SyncStatus.idle,
        message: connected
            ? 'Connected to ${provider.label}.'
            : 'Authorization cancelled.',
      );
      if (connected) {
        ref.invalidate(cloudConnectionProvider(provider));
      }
    } on OAuthException catch (error) {
      state = state.copyWith(
        status: SyncStatus.error,
        message: error.message,
      );
    } catch (error) {
      state = state.copyWith(
        status: SyncStatus.error,
        message: 'Could not connect to ${provider.label}: $error',
      );
    } finally {
      _connecting = false;
    }
  }

  Future<void> disconnect(CloudProvider provider) async {
    await ref.read(oauthSessionProvider(provider)).disconnect();
    ref.invalidate(cloudConnectionProvider(provider));
    state = state.copyWith(
      status: SyncStatus.idle,
      message: null,
      clearMessage: true,
    );
  }

  /// Best-effort sync on app open: pulls remote changes when a cloud
  /// provider is already connected. Silent by design (offline-first): a
  /// missing token or a network error changes nothing locally.
  ///
  /// [selectedCloudProviderProvider] is not persisted, so on launch it always
  /// defaults to Google Drive. A Dropbox-only user therefore falls back to the
  /// first provider that actually has a stored token.
  Future<void> syncOnStartup() async {
    try {
      final tokenStore = ref.read(secureTokenStoreProvider);
      final selected = ref.read(selectedCloudProviderProvider);

      if (!await _hasToken(tokenStore, selected)) {
        final connected = await _firstConnectedProvider(tokenStore);
        if (connected == null) {
          // Nobody connected: stay offline, no error surfaced.
          return;
        }
        ref.read(selectedCloudProviderProvider.notifier).state = connected;
      }

      await syncNow();
    } catch (_) {
      // Startup sync must never block or crash the app.
    }
  }

  Future<bool> _hasToken(
      SecureTokenStore tokenStore, CloudProvider provider) async {
    final token = await tokenStore.readToken(provider.id);
    return token != null && token.isNotEmpty;
  }

  /// Returns the first cloud provider that holds a non-empty OAuth token.
  Future<CloudProvider?> _firstConnectedProvider(
    SecureTokenStore tokenStore,
  ) async {
    for (final provider in CloudProvider.values) {
      if (await _hasToken(tokenStore, provider)) {
        return provider;
      }
    }
    return null;
  }

  Future<void> syncNow() async {
    if (state.status.isBusy) {
      return;
    }

    state = SyncState(
      status: SyncStatus.syncing,
      lastSyncedAt: state.lastSyncedAt,
    );

    try {
      final provider = ref.read(selectedCloudProviderProvider);
      final store = ref.read(remoteCsvStoreProvider);
      final token =
          await ref.read(secureTokenStoreProvider).readToken(provider.id);
      if (token == null || token.isEmpty) {
        state = state.copyWith(
          status: SyncStatus.offline,
          message: 'Connect a cloud provider before syncing.',
        );
        return;
      }

      final csvStore = ref.read(csvStoreProvider);
      final paths = ref.read(storagePathsProvider);
      final engine = ref.read(syncEngineProvider);
      final conflicts = <SyncConflict>[];

      final backupWarning = await _backupBeforeSync();

      for (final target in _targets) {
        final file = await target.resolve(paths);
        final local = await csvStore.readAll(file);
        final remote = await store.download(target.fileName);

        conflicts.addAll(
          engine.detectConflicts(
            local,
            remote,
            'id',
            fileName: target.fileName,
          ),
        );

        final merged = engine
            .mergeRows(local, remote, 'id')
            .values
            .toList(growable: false);

        await csvStore.writeAll(file, target.headers, merged);
        await store.upload(target.fileName, target.headers, merged);
      }

      // Merged rows were written back into the local CSVs; refresh every
      // provider that reads them so no view is left stale after a sync.
      ref
        ..invalidate(expenseListProvider)
        ..invalidate(budgetListProvider)
        ..invalidate(spentByBudgetProvider)
        ..invalidate(budgetSummariesProvider)
        ..invalidate(savingsPotsProvider)
        ..invalidate(availableLeftoverProvider)
        ..invalidate(goalForMonthProvider)
        ..invalidate(categoryListProvider)
        ..invalidate(expenseCategoriesProvider)
        ..invalidate(expenseBudgetLabelsProvider)
        ..invalidate(budgetCreditsProvider)
        ..invalidate(savingsTransactionsProvider);

      final conflictMessage = conflicts.isEmpty
          ? null
          : '${conflicts.length} conflict(s) resolved by most recent edit.';
      final message = [
        if (backupWarning != null) backupWarning,
        if (conflictMessage != null) conflictMessage,
      ].join(' ');

      state = state.copyWith(
        status: SyncStatus.synced,
        lastSyncedAt: DateTime.now(),
        conflicts: conflicts,
        message: message.isEmpty ? null : message,
        clearMessage: message.isEmpty,
      );
    } on OfflineException catch (error) {
      state =
          state.copyWith(status: SyncStatus.offline, message: error.message);
    } catch (error) {
      state = state.copyWith(
        status: SyncStatus.error,
        message: error.toString(),
      );
    }
  }

  /// Snapshots local CSV files before they are merged with remote data.
  ///
  /// A backup failure never blocks the sync; a warning is returned so the
  /// caller can surface it alongside the sync result.
  Future<String?> _backupBeforeSync() async {
    final settings = ref.read(settingsControllerProvider);
    if (!settings.backupBeforeSync) {
      return null;
    }

    try {
      await ref.read(backupServiceProvider).createSnapshot(
            strategy: settings.backupStrategy,
            maxCount: settings.backupMaxCount,
          );
      return null;
    } catch (error) {
      return 'Local backup failed: $error. Continuing sync.';
    }
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(
  SyncController.new,
);

class _SyncTarget {
  const _SyncTarget(this.fileName, this.headers);

  final String fileName;
  final List<String> headers;

  Future<File> resolve(StoragePaths paths) {
    return switch (fileName) {
      'budgets.csv' => paths.budgetsFile(),
      'expenses.csv' => paths.expensesFile(),
      'categories.csv' => paths.categoriesFile(),
      'savings.csv' => paths.savingsFile(),
      'goals.csv' => paths.goalsFile(),
      'leftovers.csv' => paths.leftoversFile(),
      'budget_credits.csv' => paths.budgetCreditsFile(),
      _ => throw ArgumentError.value(fileName, 'fileName', 'Unknown sync file'),
    };
  }
}
