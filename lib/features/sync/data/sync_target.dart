import 'dart:io';
import 'dart:typed_data';

import 'package:budgetious/core/platform/directory_picker.dart';

import '../domain/cloud_provider.dart';
import 'dropbox_client.dart';
import 'google_drive_client.dart';
import 'local_folder_sync_store.dart';
import 'oauth_client.dart';
import 'remote_csv_store.dart';

/// One sync destination: a [RemoteCsvStore] plus its connection lifecycle.
///
/// Every `CloudProvider.localFolder` branch that used to live in the sync
/// providers now lives here. A target answers whether it is ready to sync,
/// owns connect/disconnect, and performs the bundle reads and writes itself,
/// so callers never inspect the provider to know how to talk to it.
abstract interface class SyncTarget implements RemoteCsvStore {
  /// Which provider this target stands for.
  CloudProvider get provider;

  /// Whether this target can sync right now: a stored OAuth token for a cloud
  /// drive, a configured and reachable folder for
  /// [CloudProvider.localFolder].
  Future<bool> isConnected();

  /// Connects the target. Returns `false` when the user cancelled (an OAuth
  /// prompt dismissed, a folder picker closed) so the caller can stay quiet.
  Future<bool> connect();

  /// Forgets the connection: clears the OAuth token or the chosen folder.
  Future<void> disconnect();

  /// Message shown after a successful [connect].
  String get connectedMessage;

  /// Message shown when [connect] was cancelled, or `null` to stay silent.
  String? get cancelledMessage;

  /// Message shown when a sync is requested while [isConnected] is `false`.
  String get notConnectedMessage;
}

/// A [SyncTarget] that delegates the CSV operations to another store.
abstract class DelegatingSyncTarget implements SyncTarget {
  const DelegatingSyncTarget(this.remote);

  /// The store that actually performs the remote reads and writes.
  final RemoteCsvStore remote;

  @override
  Future<List<Map<String, String>>> download(String fileName) =>
      remote.download(fileName);

  @override
  Future<void> upload(
    String fileName,
    List<String> headers,
    List<Map<String, String>> rows,
  ) =>
      remote.upload(fileName, headers, rows);

  @override
  Future<RemoteBundleMetadata?> fetchBundleMetadata(String fileName) =>
      remote.fetchBundleMetadata(fileName);

  @override
  Future<RemoteBundleDownload?> downloadBundle(String fileName) =>
      remote.downloadBundle(fileName);

  @override
  Future<RemoteBundleMetadata?> uploadBundle(
    String fileName,
    Uint8List bytes,
  ) =>
      remote.uploadBundle(fileName, bytes);
}

/// An OAuth-backed cloud drive: Google Drive or Dropbox.
///
/// Authorization is delegated to [session], which stores and refreshes the
/// tokens; the store performs the vendor REST calls.
class OAuthSyncTarget extends DelegatingSyncTarget {
  OAuthSyncTarget({
    required this.provider,
    required this.session,
    required RemoteCsvStore remote,
  }) : super(remote);

  @override
  final CloudProvider provider;

  final OAuthSession session;

  @override
  Future<bool> isConnected() => session.isConnected();

  @override
  Future<bool> connect() => session.connect();

  @override
  Future<void> disconnect() => session.disconnect();

  @override
  String get connectedMessage => 'Connected to ${provider.label}.';

  @override
  String? get cancelledMessage => 'Authorization cancelled.';

  @override
  String get notConnectedMessage => 'Connect a cloud provider before syncing.';
}

/// A plain directory the user picked, treated as remote storage.
///
/// Any folder an external desktop client already syncs (Dropbox, Google Drive,
/// OneDrive, Syncthing) works. Connecting means picking the folder and handing
/// it to [onFolderChosen]; `null` clears the configuration.
class LocalFolderSyncTarget extends DelegatingSyncTarget {
  LocalFolderSyncTarget({
    required String? folderPath,
    required DirectoryPicker picker,
    required Future<void> Function(String? folderPath) onFolderChosen,
  })  : _folderPath = folderPath,
        _picker = picker,
        _onFolderChosen = onFolderChosen,
        super(LocalFolderSyncStore(folderPath: folderPath));

  final String? _folderPath;
  final DirectoryPicker _picker;
  final Future<void> Function(String? folderPath) _onFolderChosen;

  @override
  CloudProvider get provider => CloudProvider.localFolder;

  @override
  Future<bool> isConnected() async {
    final path = _folderPath?.trim();
    if (path == null || path.isEmpty) {
      return false;
    }
    return Directory(path).exists();
  }

  @override
  Future<bool> connect() async {
    final picked = await _picker.pickDirectory(
      dialogTitle: 'Choose sync folder',
      initialDirectory: _folderPath,
    );
    final path = picked?.trim();
    if (path == null || path.isEmpty) {
      // Cancelled: leave the current configuration untouched.
      return false;
    }
    await _onFolderChosen(path);
    return true;
  }

  @override
  Future<void> disconnect() => _onFolderChosen(null);

  @override
  String get connectedMessage => 'Connected to local folder.';

  /// A dismissed folder picker changes nothing, so it shows no message.
  @override
  String? get cancelledMessage => null;

  @override
  String get notConnectedMessage =>
      'Choose a local sync folder before syncing.';
}

/// Builds the [SyncTarget] for an OAuth [provider].
///
/// [CloudProvider.localFolder] never uses OAuth; [LocalFolderSyncTarget] is
/// constructed directly with the picked folder instead.
SyncTarget buildOAuthSyncTarget(CloudProvider provider, OAuthSession session) {
  return switch (provider) {
    CloudProvider.localFolder => throw UnsupportedError(
        'Local folder sync does not use OAuth.',
      ),
    CloudProvider.googleDrive => OAuthSyncTarget(
        provider: provider,
        session: session,
        remote: GoogleDriveClient(session: session),
      ),
    CloudProvider.dropbox => OAuthSyncTarget(
        provider: provider,
        session: session,
        remote: DropboxClient(session: session),
      ),
  };
}
