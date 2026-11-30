# SAVE.md — Safe Cloud Save & Sync

How Budgetious keeps local CSV data safe when syncing to Google Drive or Dropbox,
especially when more than one device/client touches the same files.

## The problem

Local backups prevent *corruption recovery*, but they do not prevent *lost
updates*. The current uploads use Dropbox `mode: "overwrite"` and Google Drive
create/replace, so if another client writes between our download and our upload,
their change is silently overwritten.

Two distinct risks:

1. **Overwrite (lost update)** — a stale snapshot is pushed over a newer one.
2. **Corruption / partial state** — a crash mid-sync leaves some files updated
   and others not.

Backups only help you recover *after* the damage. The protection has to happen
*before* the write.

## Recommended approach

Keep the existing per-row **last-write-wins by `updatedAt`** policy, and add
file-level **optimistic concurrency** plus a **local backup net**.

### 1. Revision guard (compare-and-swap) on upload

The core fix. Capture a revision token when downloading, then require it on the
matching upload.

- **Dropbox:** `download` returns a `rev`; upload with `WriteMode.update(rev)`
  fails if the remote file changed.
- **Google Drive:** track `revisionId`/`modifiedTime`; upload with
  `If-Match`/`If-Unmodified-Since` so the write is rejected on mismatch.

This turns "overwrite whatever is there" into "write only if nothing changed since
I read it". A rejected write is the signal that another client won the race.

### 2. Re-download + re-merge retry loop

When an upload is rejected with a conflict:

1. Re-download the latest remote rows.
2. Re-run `SyncEngine.mergeRows` against the current local rows.
3. Retry the upload (bounded, e.g. 3 attempts).

This is what makes the `updatedAt` last-write-wins rule *correct* under
concurrency — the stale snapshot is refreshed before it is pushed again.

### 3. Local backup / rollback (the safety net)

Before any sync writes, snapshot all local CSVs into
`<dataDir>/backups/backup-<timestamp>/`. Keep the last N (e.g. 10) and prune
older ones. Also record the remote revision that was about to be replaced so a
bad push can be rolled back.

This is recovery, not prevention — keep it, but don't rely on it alone.

### 4. Atomic multi-file snapshot (commit marker)

The engine currently uploads `budgets.csv`, `expenses.csv`, and `categories.csv`
one at a time, so a mid-sync failure leaves a partial remote state. Write a
`meta.json` commit marker *last* with a sync id/checksum. Another client only
treats the remote snapshot as valid when the marker matches. This prevents a
reader from consuming a half-written state.

## Conflict policy

Sticking with **last-write-wins by `updatedAt`** (already in `sync_engine.dart`).
The known weakness is wall-clock skew between devices: if two clocks disagree,
the "wrong" row can win, and the revision guard does not catch that (it only
guards the whole file). This is acceptable for the app's scale; the merge point
is isolated enough to upgrade to a per-row monotonic version counter later if
needed.

## Where the changes land

| Concern | File |
| --- | --- |
| Revision token on download/upload | `lib/features/sync/data/remote_csv_store.dart` |
| Conditional write plumbing (Dropbox) | `lib/features/sync/data/dropbox_client.dart` |
| Conditional write plumbing (Drive) | `lib/features/sync/data/google_drive_client.dart` |
| Retry loop + backup trigger | `lib/features/sync/presentation/providers.dart` |
| Backup directory resolution | `lib/core/storage/storage_paths.dart` |
| Merge rules (unchanged for now) | `lib/features/sync/domain/sync_engine.dart` |
