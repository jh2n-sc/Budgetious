import 'package:budgetious/core/platform/directory_picker.dart';
import 'package:budgetious/core/secure_storage/secure_token_store.dart';
import 'package:budgetious/core/storage/storage_providers.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/csv_archive_service.dart';
import '../data/oauth_client.dart';
import '../data/remote_csv_store.dart';
import '../data/sync_bundle_codec.dart';
import '../data/sync_target.dart';
import '../domain/cloud_provider.dart';
import '../domain/sync_engine.dart';
import '../domain/sync_orchestrator.dart';
import '../domain/sync_status.dart';

export 'package:budgetious/core/storage/storage_providers.dart'
    show csvStoreProvider, storagePathsProvider;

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

final syncEngineProvider = Provider<SyncEngine>((ref) => const SyncEngine());

final backupServiceProvider = Provider<BackupService>((ref) {
  final customBackupDir = ref.watch(
    settingsControllerProvider.select((settings) => settings.customBackupDir),
  );
  return BackupService(
    storagePaths: ref.watch(storagePathsProvider),
    customBackupsDirPath: customBackupDir,
  );
});

/// The synced preferences behind [settingsControllerProvider], as the archive
/// service consumes them.
///
/// Reads wait for the persisted values to finish restoring, so an export never
/// writes the defaults a not-yet-loaded controller is showing.
class SettingsControllerSyncedSettingsStore implements SyncedSettingsStore {
  const SettingsControllerSyncedSettingsStore(this._ref);

  final Ref _ref;

  @override
  Future<SyncedSettings> read() async {
    await _ref.read(settingsControllerProvider.notifier).ensureLoaded();
    return _ref.read(settingsControllerProvider).syncedSettings;
  }

  @override
  Future<void> write(SyncedSettings settings) => _ref
      .read(settingsControllerProvider.notifier)
      .applySyncedSettings(settings);
}

final appDataArchiveServiceProvider = Provider<AppDataArchiveService>((ref) {
  return AppDataArchiveService(
    paths: ref.watch(storagePathsProvider),
    store: ref.watch(csvStoreProvider),
    settingsStore: SettingsControllerSyncedSettingsStore(ref),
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

/// The [SyncTarget] for [provider]: the one place that knows how a destination
/// is reached, whether it is connected, and how to connect or disconnect it.
///
/// The local-folder target is rebuilt whenever the configured folder changes,
/// so it always wraps the path the settings currently hold.
final syncTargetProvider = Provider.family<SyncTarget, CloudProvider>((
  ref,
  provider,
) {
  if (provider.isOAuth) {
    final session = ref.watch(oauthSessionProvider(provider));
    return buildOAuthSyncTarget(provider, session);
  }

  final folderPath = ref.watch(
    settingsControllerProvider.select((s) => s.localSyncFolderPath),
  );
  final settings = ref.read(settingsControllerProvider.notifier);
  return LocalFolderSyncTarget(
    folderPath: folderPath,
    picker: ref.watch(directoryPickerProvider),
    onFolderChosen: settings.setLocalSyncFolderPath,
  );
});

/// The active sync target, selected by [selectedCloudProviderProvider].
///
/// UI and providers depend on this vendor-neutral interface only.
final remoteCsvStoreProvider = Provider<RemoteCsvStore>(
  (ref) =>
      ref.watch(syncTargetProvider(ref.watch(selectedCloudProviderProvider))),
);

/// Whether each sync target is ready to sync right now.
///
/// A cloud drive reports a stored OAuth token, [CloudProvider.localFolder]
/// reports a configured folder that still exists on disk. The check lives on
/// the target, so no caller needs to know which kind it is looking at.
final cloudConnectionProvider = FutureProvider.family<bool, CloudProvider>(
  (ref, provider) => ref.watch(syncTargetProvider(provider)).isConnected(),
);

/// Remembers the remote bundle metadata this device wrote last, per target.
final syncFingerprintProvider = Provider<SyncFingerprint>(
  (ref) => SyncFingerprint(),
);

/// Owns the whole multi-table tombstone-first merge protocol.
final syncOrchestratorProvider = Provider<SyncOrchestrator>((ref) {
  return SyncOrchestrator(
    paths: ref.watch(storagePathsProvider),
    store: ref.watch(csvStoreProvider),
    engine: ref.watch(syncEngineProvider),
    codec: ref.watch(syncBundleCodecProvider),
    fingerprint: ref.watch(syncFingerprintProvider),
  );
});

/// Riverpod state shell around [SyncOrchestrator] and the [SyncTarget] seam.
///
/// It only sequences: pick the target, ask whether it is connected, run the
/// merge, publish the resulting [SyncState].
class SyncController extends Notifier<SyncState> {
  bool _connecting = false;

  @override
  SyncState build() => const SyncState();

  SyncStatus get status => state.status;

  /// Marks [provider] as the active sync target and remembers it so the next
  /// launch restores the same choice.
  Future<void> selectProvider(CloudProvider provider) async {
    ref.read(selectedCloudProviderProvider.notifier).state = provider;
    await ref
        .read(settingsControllerProvider.notifier)
        .setPreferredSyncProviderId(provider.id);
  }

  Future<void> connect(CloudProvider provider) async {
    if (_connecting) {
      return;
    }
    _connecting = true;
    final target = ref.read(syncTargetProvider(provider));
    try {
      final connected = await target.connect();
      if (connected) {
        ref.read(selectedCloudProviderProvider.notifier).state = provider;
        // The target itself changed (new folder) and is now connected.
        ref.invalidate(syncTargetProvider(provider));
        ref.invalidate(cloudConnectionProvider(provider));
        await ref
            .read(settingsControllerProvider.notifier)
            .setPreferredSyncProviderId(provider.id);
      }

      state = state.copyWith(
        status: SyncStatus.idle,
        message: connected ? target.connectedMessage : target.cancelledMessage,
        clearMessage: !connected && target.cancelledMessage == null,
      );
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

  /// Lets the user pick the folder that acts as the remote sync target.
  ///
  /// Any folder an external desktop client already keeps in sync (Dropbox,
  /// Google Drive, OneDrive, Syncthing) works; nothing here touches a network.
  Future<void> connectLocalFolder() => connect(CloudProvider.localFolder);

  /// Forgets the configured local sync folder.
  Future<void> disconnectLocalFolder() => disconnect(CloudProvider.localFolder);

  Future<void> disconnect(CloudProvider provider) async {
    final target = ref.read(syncTargetProvider(provider));
    await target.disconnect();
    ref.invalidate(syncTargetProvider(provider));
    ref.invalidate(cloudConnectionProvider(provider));
    state = state.copyWith(
      status: SyncStatus.idle,
      message: null,
      clearMessage: true,
    );
  }

  /// Best-effort sync on app open: pulls remote changes when a sync target is
  /// already connected. Silent by design (offline-first): a missing token or a
  /// network error changes nothing locally.
  ///
  /// [selectedCloudProviderProvider] is not persisted, so on launch it always
  /// defaults to Google Drive. A Dropbox-only user therefore falls back to the
  /// first target that is actually connected.
  Future<void> syncOnStartup() async {
    try {
      // Persisted preferences are still restoring when the app starts, so
      // wait for them before anything reads backupBeforeSync.
      await ref.read(settingsControllerProvider.notifier).ensureLoaded();

      final preferred = cloudProviderFromId(
        ref.read(settingsControllerProvider).preferredSyncProviderId,
      );

      // The provider persisted on the last successful connect wins, so a
      // local-folder or Dropbox-only user never gets pulled back to Drive.
      if (preferred != null && await _isConnected(preferred)) {
        ref.read(selectedCloudProviderProvider.notifier).state = preferred;
        await syncNow();
        return;
      }

      final selected = ref.read(selectedCloudProviderProvider);
      if (!await _isConnected(selected)) {
        final connected = await _firstConnectedProvider();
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

  /// Whether [provider] can sync right now, as reported by its own target.
  Future<bool> _isConnected(CloudProvider provider) =>
      ref.read(syncTargetProvider(provider)).isConnected();

  /// Returns the first target that is ready to sync, preferring the local
  /// folder when one is configured and reachable.
  Future<CloudProvider?> _firstConnectedProvider() async {
    for (final provider in CloudProvider.values) {
      if (await _isConnected(provider)) {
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
      // The pre-sync snapshot decision reads backupBeforeSync, which is only
      // correct once the stored preferences have been restored. The synced
      // subset is read after that too, so a merge never uploads defaults the
      // user has since changed.
      await ref.read(settingsControllerProvider.notifier).ensureLoaded();
      final localSettings = ref.read(settingsControllerProvider).syncedSettings;

      final provider = ref.read(selectedCloudProviderProvider);
      final target = ref.read(syncTargetProvider(provider));
      if (!await target.isConnected()) {
        state = state.copyWith(
          status: SyncStatus.offline,
          message: target.notConnectedMessage,
        );
        return;
      }

      final result = await ref.read(syncOrchestratorProvider).syncWith(
            ref.read(remoteCsvStoreProvider),
            targetKey: provider.id,
            backup: _backupBeforeSync,
            localSettings: localSettings,
          );

      // The merge is committed only now that the bundle carrying it is on the
      // remote, so a failed upload never rewrites local preferences.
      if (result.mergedSettings != localSettings) {
        await ref
            .read(settingsControllerProvider.notifier)
            .applySyncedSettings(result.mergedSettings);
      }

      // Merged rows were written back into the local CSVs; one revision bump
      // re-reads every CSV-backed provider so no view is left stale.
      notifyLocalDataChanged(ref);

      final conflictMessage = result.conflicts.isEmpty
          ? null
          : '${result.conflicts.length} conflict(s) resolved by most recent '
              'edit.';
      final message = [
        if (result.backupWarning != null) result.backupWarning!,
        if (conflictMessage != null) conflictMessage,
      ].join(' ');

      state = state.copyWith(
        status: SyncStatus.synced,
        lastSyncedAt: DateTime.now(),
        conflicts: result.conflicts,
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
            // The currency and month start day travel with the data, so a
            // restore brings the preferences back too.
            settings: settings.syncedSettings,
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
