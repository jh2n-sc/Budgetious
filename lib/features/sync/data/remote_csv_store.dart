/// Vendor-neutral access to remote CSV files.
///
/// Feature code depends on this interface only; Google Drive and Dropbox are
/// interchangeable implementations so the UI and providers never depend on a
/// specific cloud vendor.
abstract interface class RemoteCsvStore {
  Future<List<Map<String, String>>> download(String fileName);

  Future<void> upload(
    String fileName,
    List<String> headers,
    List<Map<String, String>> rows,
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
