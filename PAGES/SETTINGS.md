# Settings

## Current state

Settings are implemented in `features/settings` and persisted with
`shared_preferences` (non-secret preferences only). The screen
(`SettingsScreen`) exposes:

- **Currency** — USD, EUR, GBP, PHP, or JPY (default USD). Amounts throughout the
  app use the selected currency via `CurrencyText`.
- **Appearance** — system, light, or dark theme mode.
- **Category manager** — add/edit/remove expense categories.
- **Sync** — sync status, manual "Sync now", CSV import/export, and
  connect/disconnect controls for Google Drive and Dropbox.
- **Local backups** — snapshot CSV files before a cloud sync:
  - Toggle backup-before-sync on/off (on by default).
  - Strategy: timestamped (retain N) or latest-only.
  - Retention count: 1, 3, 5, 10, or 20 snapshots (default 5).

Secrets such as OAuth tokens are not stored here; they go to
`flutter_secure_storage` via `SecureTokenStore`.

## List and export backups

Backup snapshots are created by `BackupService.createSnapshot` and can be listed
with `BackupService.listSnapshots` (newest first). There is currently no UI for
listing or exporting those snapshots, so this is requested work:

- A backup list screen showing created snapshots.
- A way to export a selected snapshot's CSV files.
