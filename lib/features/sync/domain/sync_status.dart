/// Lifecycle of an explicit cloud-sync run.
///
/// Cloud sync is always user-triggered; [idle] is the state of a fresh app
/// session and [offline] means a sync attempt could not reach the cloud
/// provider while local data was left untouched.
enum SyncStatus {
  idle,
  syncing,
  synced,
  offline,
  error;

  bool get isBusy => this == SyncStatus.syncing;

  bool get hasFailed => this == SyncStatus.offline || this == SyncStatus.error;
}
