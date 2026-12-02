import 'dart:typed_data';

/// Lightweight metadata for the remote `budgetious_sync.zip` bundle.
///
/// [revision] and [contentHash] are vendor-specific identifiers (Drive file id
/// / md5, Dropbox `rev` / `content_hash`) used to detect remote changes without
/// downloading the whole bundle.
class RemoteBundleMetadata {
  const RemoteBundleMetadata({
    this.revision,
    this.contentHash,
    this.modifiedAt,
  });

  final String? revision;
  final String? contentHash;
  final DateTime? modifiedAt;
}

/// A downloaded bundle plus the metadata reported alongside it.
class RemoteBundleDownload {
  const RemoteBundleDownload({required this.bytes, this.metadata});

  final Uint8List bytes;
  final RemoteBundleMetadata? metadata;
}

/// Vendor-neutral access to remote CSV files and the sync bundle.
///
/// Feature code depends on this interface only; Google Drive and Dropbox are
/// interchangeable implementations so the UI and providers never depend on a
/// specific cloud vendor.
///
/// The per-file [download]/[upload] methods remain for the one-time legacy
/// migration fallback; new syncs use the single [uploadBundle] /
/// [downloadBundle] `.zip` pair.
abstract interface class RemoteCsvStore {
  Future<List<Map<String, String>>> download(String fileName);

  Future<void> upload(
    String fileName,
    List<String> headers,
    List<Map<String, String>> rows,
  );

  /// Metadata for `fileName` as a bundle, or `null` when it does not exist yet.
  Future<RemoteBundleMetadata?> fetchBundleMetadata(String fileName);

  /// Downloads the bundle `fileName`, or `null` when it does not exist yet.
  Future<RemoteBundleDownload?> downloadBundle(String fileName);

  /// Uploads [bytes] as the bundle `fileName` and returns its new metadata.
  Future<RemoteBundleMetadata?> uploadBundle(
    String fileName,
    Uint8List bytes,
  );
}

/// Raised when a remote store cannot reach its cloud because the user is not
/// connected. The sync controller maps this to `SyncStatus.offline`.
class OfflineException implements Exception {
  const OfflineException([this.message = 'Not connected to a cloud provider.']);

  final String message;

  @override
  String toString() => 'OfflineException: $message';
}
