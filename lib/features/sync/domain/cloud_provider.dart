/// Cloud providers Budgetious can sync its CSV files with.
///
/// [localFolder] is not a cloud at all: it is a plain directory the user picks
/// (typically a folder kept in sync by a Dropbox, Google Drive, OneDrive or
/// Syncthing desktop client). It joins the enum so the rest of the app can
/// treat every sync target through one vendor-neutral interface.
enum CloudProvider {
  localFolder,
  googleDrive,
  dropbox;

  /// Whether the provider needs an OAuth flow and access tokens.
  bool get isOAuth => this != CloudProvider.localFolder;

  /// Stable key used for OAuth tokens in [SecureTokenStore] and for the
  /// persisted preferred-provider preference.
  String get id => switch (this) {
        CloudProvider.localFolder => 'local_folder',
        CloudProvider.googleDrive => 'google_drive',
        CloudProvider.dropbox => 'dropbox',
      };

  String get label => switch (this) {
        CloudProvider.localFolder => 'Local Folder',
        CloudProvider.googleDrive => 'Google Drive',
        CloudProvider.dropbox => 'Dropbox',
      };
}

/// Maps a persisted provider [id] back to a [CloudProvider], or `null` when the
/// value is unknown or missing.
CloudProvider? cloudProviderFromId(String? id) {
  return switch (id) {
    'local_folder' => CloudProvider.localFolder,
    'google_drive' => CloudProvider.googleDrive,
    'dropbox' => CloudProvider.dropbox,
    _ => null,
  };
}
