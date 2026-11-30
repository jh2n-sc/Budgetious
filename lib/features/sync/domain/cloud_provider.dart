/// Cloud providers Budgetious can sync its CSV files with.
enum CloudProvider {
  googleDrive,
  dropbox;

  /// Stable key used for OAuth tokens in [SecureTokenStore].
  String get id => switch (this) {
        CloudProvider.googleDrive => 'google_drive',
        CloudProvider.dropbox => 'dropbox',
      };

  String get label => switch (this) {
        CloudProvider.googleDrive => 'Google Drive',
        CloudProvider.dropbox => 'Dropbox',
      };
}
