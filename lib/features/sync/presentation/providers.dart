import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/secure_storage/secure_token_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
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
import '../data/sync_bundle_codec.dart';
import '../data/sync_tables.dart';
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

final appDataArchiveServiceProvider = Provider<AppDataArchiveService>((ref) {
  return AppDataArchiveService(
    paths: ref.watch(storagePathsProvider),
    store: ref.watch(csvStoreProvider),
    codec: ref.watch(syncBundleCodecProvider),
    engine: ref.watch(syncEngineProvider),
    backupService: ref.watch(backupServiceProvider),
  );
});

/// Local pre-sync/pre-import backup snapshots, newest first.
final backupSnapshotsProvider = FutureProvider<List<BackupSnapshot>>(
  (ref) => ref.watch(backupServiceProvider).listSnapshots(),
);

/// The cloud provider the user picked in the settings panel.
final selectedCloudProviderProvider = StateProvider<CloudProvider>(
  (ref) => CloudProvider.googleDrive,
);

final oauthFlowProvider = Provider<OAuthFlow>((ref) => OAuthFlow());

/// Per-provider OAuth session that stores and refreshes tokens securely.
final oauthSessionProvider = Provider.family<OAuthSession, CloudProvider>((
  ref,
  provider,
) {
  return OAuthSession(
    provider: provider,
    store: ref.watch(secureTokenStoreProvider),
    flow: ref.watch(oauthFlowProvider),
  );
});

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
    provider,
    ref.watch(oauthSessionProvider(provider)),
  );
});

/// Whether each cloud provider currently has a stored OAuth token.
///
/// Reads token presence from [SecureTokenStore] so the vendor-neutral
/// [RemoteCsvStore] interface stays limited to download/upload.
final cloudConnectionProvider = FutureProvider.family<bool, CloudProvider>((
  ref,
  provider,
) async {
  return ref.watch(oauthSessionProvider(provider)).isConnected();
});

class SyncController extends Notifier<SyncState> {
  bool _connecting = false;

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
      state = state.copyWith(status: SyncStatus.error, message: error.message);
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
    SecureTokenStore tokenStore,
    CloudProvider provider,
  ) async {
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
      final codec = ref.read(syncBundleCodecProvider);
      final conflicts = <SyncConflict>[];

      final backupWarning = await _backupBeforeSync();

      // Prefer the single `.zip` bundle. When it does not exist remotely yet,
      // fall back once to the legacy per-file CSVs so existing cloud users
      // migrate seamlessly: the merged result is written back as a bundle.
      final remoteBundle = await store.downloadBundle(
        SyncBundleCodec.bundleFileName,
      );
      final remoteTables = remoteBundle != null
          ? codec.decode(remoteBundle.bytes).tables
          : await _downloadLegacyTables(store);

      final mergedTables =
          <String, ({List<String> headers, List<Map<String, String>> rows})>{};

      // Tombstones are merged first: every other table is then filtered
      // through the result, which both keeps a deleted row out of the local
      // CSVs and strips it from the uploaded bundle.
      final tombstoneTable = syncedTables.firstWhere(
        (table) => table.fileName == deletedRecordsFileName,
      );
      final tombstoneFile = await tombstoneTable.resolve(paths);
      final mergedTombstones = engine
          .mergeRows(
            await csvStore.readAll(tombstoneFile),
            remoteTables[deletedRecordsFileName] ?? const [],
            'id',
          )
          .values
          .toList(growable: false);
      await csvStore.writeAll(
        tombstoneFile,
        tombstoneTable.headers,
        mergedTombstones,
      );
      mergedTables[deletedRecordsFileName] = (
        headers: tombstoneTable.headers,
        rows: mergedTombstones,
      );

      for (final table in syncedTables) {
        if (table.fileName == deletedRecordsFileName) {
          continue;
        }

        final file = await table.resolve(paths);
        final local = await csvStore.readAll(file);
        final remote = remoteTables[table.fileName] ?? const [];

        conflicts.addAll(
          engine.detectConflicts(
            local,
            remote,
            'id',
            fileName: table.fileName,
            tableName: table.fileName,
            tombstones: mergedTombstones,
          ),
        );

        final merged = engine
            .filterTombstoned(
              engine.mergeRows(local, remote, 'id'),
              tableName: table.fileName,
              tombstones: mergedTombstones,
            )
            .values
            .toList(growable: false);

        await csvStore.writeAll(file, table.headers, merged);
        mergedTables[table.fileName] = (headers: table.headers, rows: merged);
      }

      await store.uploadBundle(
        SyncBundleCodec.bundleFileName,
        codec.encode(tables: mergedTables),
      );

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
      state = state.copyWith(
        status: SyncStatus.offline,
        message: error.message,
      );
    } catch (error) {
      state = state.copyWith(
        status: SyncStatus.error,
        message: error.toString(),
      );
    }
  }

  /// Fetches the legacy per-file CSVs so an existing cloud account migrates
  /// into a single bundle on its first sync.
  Future<Map<String, List<Map<String, String>>>> _downloadLegacyTables(
    RemoteCsvStore store,
  ) async {
    final tables = <String, List<Map<String, String>>>{};
    for (final table in syncedTables) {
      tables[table.fileName] = await store.download(table.fileName);
    }
    return tables;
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
      final snapshot = await ref.read(backupServiceProvider).createSnapshot(
            strategy: settings.backupStrategy,
            maxCount: settings.backupMaxCount,
          );
      if (snapshot != null) {
        // A new pre-sync snapshot should appear in Settings immediately.
        ref.invalidate(backupSnapshotsProvider);
      }
      return null;
    } catch (error) {
      return 'Local backup failed: $error. Continuing sync.';
    }
  }
}

final syncBundleCodecProvider = Provider<SyncBundleCodec>(
  (ref) => const SyncBundleCodec(),
);

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(
  SyncController.new,
);
