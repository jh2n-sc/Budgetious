# ARCHITECTURE.md

## Overview

Budgetious is a single Flutter codebase compiled to iOS, Android, Windows, and Linux.
It has no backend: user data lives in local CSV files, and an optional cloud layer syncs
those files to Google Drive and/or Dropbox.

Core constraints that shape the architecture:

- Offline-first — budgeting must work with no network.
- No backend — all business logic runs on-device.
- CSV as the source of truth — cloud services are just storage/transport.
- Optional sync — cloud state must never leak into local-only flows.

## Layers

```
presentation  ->  domain  ->  data
   widgets         models     repositories
   providers       services   CSV store
                              cloud clients
```

Data flows one way:

```
UI event -> provider/controller -> service -> repository -> CSV file / cloud
                                    |
                                    v
                              provider state -> UI rebuild
```

- **presentation** renders state and dispatches intents. No business logic here.
- **domain** holds immutable models, value objects, and pure business rules
  (budget/expense math, CSV schema).
- **data** reads and writes CSV, talks to cloud APIs, and adapts between DTOs and
  domain models.

## Directory structure

Feature-first layout:

```text
lib/
  app/                      # app bootstrap, router, theme
  core/                     # cross-feature: storage, sync, secure storage, csv
  features/
    budgets/
      data/
      domain/
      presentation/
    expenses/
      data/
      domain/
      presentation/
    sync/
      data/                 # Drive + Dropbox clients
      domain/               # sync engine, conflict handling
      presentation/
```

## Local storage (CSV)

All data lives under the app documents directory resolved by `path_provider`.

```
<documents>/budgetious/
  budgets.csv
  expenses.csv
  categories.csv
  meta.json       # schema version + sync metadata
```

Rules:

- Every CSV file carries a schema version in `meta.json`; readers migrate old rows on read.
- Parsing/exporting is centralized in `core/csv` so column layout is defined in one place.
- Writes are atomic (write temp file, then rename) to avoid corrupting data on crash.

## State management

Riverpod is the single state container and DI mechanism.

- Providers own data and side effects; widgets stay stateless.
- Repository/service instances are exposed as providers.
- Derived view state (e.g. "budget remaining this month") is computed in providers,
  not in widgets.
- Cloud sync state lives in `features/sync` and is kept separate from local
  budget/expense providers.

## Navigation

`go_router` owns all navigation. Routes are declared in one place (`app/router.dart`)
and reference Riverpod-backed screens.

## Platform-adaptive presentation

The same five branches (Home, Budgets, Expenses, Savings, Settings) render a
mobile UI on iOS/Android and a desktop UI on Windows/Linux. The split lives
entirely in the `presentation` layer:

```text
GoRouter StatefulShellRoute
  -> AdaptiveAppShell (app/router.dart)
       -> TargetPlatform.linux / windows : DesktopShell (app/desktop_shell.dart)
       -> TargetPlatform.iOS / android   : HomeScreen (app/home_screen.dart)
  -> platform gate per feature screen:
       desktop_*_screen.dart  (desktop platforms)
       *_screen.dart         (mobile platforms)
```

Rules:

- `AdaptiveAppShell` picks the shell once; each feature screen picks its own
  variant by `TargetPlatform`, so a single branch can still be tested on any device.
- Desktop screens reuse every repository, model, and provider — only widgets differ.
- Shared desktop primitives live in `lib/core/widgets/desktop/`
  (`DesktopPageHeader`, adaptive modal, `DesktopSideDrawer`, `DesktopEmptyState`).
- Desktop-only preferences (sidebar collapse state, expense column widths) are
  Riverpod notifiers persisted through `shared_preferences`; they never affect
  mobile layout.
- Desktop windows range from 840×560 to any maximized size; every screen must stay
  overflow-free at both extremes (`test/desktop/` enforces this).

## Cloud sync

Google Drive and Dropbox are treated identically: remote CSV-file stores.

- OAuth tokens and secrets are stored in `flutter_secure_storage`.
- The sync engine is an explicit, user-triggered (or scheduled) flow, never a
  background assumption.
- Sync works by reading remote CSV files, merging with local state, and pushing back.
- Conflict policy starts simple: last-write-wins keyed by per-row updated timestamps.

## Offline-first flow

1. App always reads/writes local CSV.
2. When online and the user enables sync, the sync engine diffs local vs remote.
3. On failure, local data is untouched and the app keeps working.

## Security

- No secrets in source or in CSV files.
- OAuth refresh tokens live only in platform secure storage
  (Keychain on iOS/macOS, Keystore on Android, libsecret on Linux, DPAPI on Windows).

## Cross-platform notes

- Filesystem access goes through `path_provider`, never hardcoded paths.
- Any desktop-only plugin must be verified on both Windows and Linux before adoption.
- Platform channels are isolated behind repositories so feature code stays Dart-only.
