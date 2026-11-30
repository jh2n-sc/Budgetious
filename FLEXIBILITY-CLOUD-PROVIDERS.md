# Flexible Cloud Providers Sync Architecture

## Goal

Give Budgetious cross-device sync without a backend, keeping CSV files as the source
of truth. Sync must work across all four targets (iOS, Android, Windows, Linux) and
support multiple cloud providers (Dropbox, Google Drive, Proton Drive, and a plain
filesystem folder). Local-only offline storage must remain unchanged and fully
functional on every platform.

## Problem

"Dropbox folder" is a filesystem concept that only exists where a Dropbox client
mounts a real directory:

- **Windows/Linux desktop** — a real `~/Dropbox` synced folder exists and can be
  pointed at with `dart:io`.
- **iOS** — the Dropbox entry in the Files app is a file-provider extension, only
  reachable through `UIDocumentPickerViewController` (security-scoped URL), not a path.
- **Android** — there is no Dropbox folder in the filesystem. The Dropbox Android app
  exposes files only through the Storage Access Framework, and only when installed.

So folder-sync cannot be implemented identically on Android. The fix is a single
generic abstraction with pluggable backends: a filesystem backend for desktop, and
cloud-provider API backends for Android/iOS.

## Approach

Introduce one `RemoteFileStore` interface that the sync engine talks to. Each backend
implements the same four operations. The sync engine is provider-agnostic, so adding
a new provider is only a new backend class plus a provider entry.

### Core abstraction

```dart
// lib/features/sync/domain/remote_file_store.dart
abstract interface class RemoteFileStore {
  Future<List<RemoteFileRef>> list();
  Future<String> download(String path);
  Future<void> upload(String path, String content);
  Future<void> delete(String path);
}
```

Backends:

| Backend | File | Transport |
| --- | --- | --- |
| Directory (desktop Dropbox folder) | `data/directory_file_store.dart` | `dart:io` `File` |
| Dropbox | `data/dropbox_file_store.dart` | Dropbox API v2 (OAuth) |
| Google Drive | `data/google_drive_file_store.dart` | Google Drive REST API |
| Proton Drive | `data/proton_drive_file_store.dart` | Proton Drive SDK (preview, platform channel) |

### Sync engine

`lib/features/sync/domain/sync_engine.dart` — written once against `RemoteFileStore`:

1. `list()` remote files.
2. `download()` each remote CSV (`budgets.csv`, `expenses.csv`,
   `categories.csv`, `meta.json`).
3. Merge with local rows using `updatedAt` (last-write-wins).
4. `upload()` merged CSVs back.
5. Write `meta.json` (schema version + sync metadata).

### Backend selection

A Riverpod provider picks the active backend per platform:

- **Windows/Linux**: `DirectoryFileStore` pointed at a user-selected Dropbox folder
  (never a hardcoded path).
- **Android/iOS**: a cloud backend the user chooses in the Sync section of Settings
  (Dropbox / Google Drive / Proton Drive).

The Sync section in Settings becomes a real provider/folder picker + "Sync now"
action, replacing the current placeholder.

## Files to create

```
lib/features/sync/
  domain/remote_file_store.dart
  domain/remote_file_ref.dart
  domain/sync_engine.dart
  data/directory_file_store.dart
  data/dropbox_file_store.dart
  data/google_drive_file_store.dart
  data/proton_drive_file_store.dart
  sync_providers.dart
```

## Files to modify

- `lib/features/sync/presentation/sync_screen.dart` — replace placeholder with real
  sync UI (provider picker, folder picker, sync button, status).
- `lib/app/router.dart` — no route change expected; sync route already exists.

## Reuse existing code

- `lib/core/storage/storage_paths.dart` — local CSV directory resolution (offline
  source of truth; unchanged).
- `lib/core/csv/csv_store.dart` — `readAll()` / `writeAll()` for CSV I/O.
- `lib/core/csv/csv_schema.dart` — canonical column layout + schema version.
- `lib/core/secure_storage/secure_token_store.dart` — OAuth token storage for
  Dropbox/Google Drive backends.

## Dependencies to add

- `googleapis` + `google_sign_in` — Google Drive backend.
- `http` — Dropbox API v2 calls (or a Dropbox Dart package if preferred).
- Proton Drive: no stable pub package; implement behind a platform channel using the
  Proton Drive SDK preview (Kotlin on Android, Swift on iOS). Keep this backend
  isolated and non-blocking for launch.

## Proton Drive caveat

Proton Drive's SDK is a preview and is not officially supported for third-party use
yet. It ships Kotlin (Android) and Swift (iOS) bindings, so it is a viable future
backend, but it should be added last and hidden behind the same interface so it never
affects the stable Dropbox/Drive/folder paths.

## Verification

1. `flutter analyze` — no new analyzer errors.
2. `dart format --set-exit-if-changed lib test` — formatting clean.
3. `flutter test` — unit tests for `SyncEngine` against a fake `RemoteFileStore`
   (list/download/upload/merge, last-write-wins conflict resolution); no network in
   tests.
4. Manual desktop check: pick a folder containing CSV files, sync, confirm merge and
   `meta.json` update.
5. Manual Android check: sign in to a cloud provider, sync, confirm CSV round-trip.
6. Offline check: disable network, confirm local CSV read/write still works with sync
   disabled.
