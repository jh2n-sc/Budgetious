# Budgetious

🍎 A budgeting app to enter budgets and expenses, then check and improve your budgeting habits.

- **iOS-first**, Android-ready, and a native **desktop app for Windows + Linux** — all from a single Flutter codebase
- **Offline-first** — every core flow works with no network
- **No backend** — data lives in local CSV files; optional cloud sync via Google Drive and/or Dropbox

## Tech Stack

| Area | Choice |
| --- | --- |
| UI + app framework | [Flutter](https://flutter.dev) (Dart) |
| State management | [Riverpod](https://riverpod.dev) |
| Navigation | [go_router](https://pub.dev/packages/go_router) |
| Local storage | CSV files via `path_provider` (schema-versioned, migrated on read) |
| Preferences | `shared_preferences` (desktop sidebar + expense column layouts) |
| Secrets/tokens | `flutter_secure_storage` (Keychain / Keystore / libsecret / DPAPI) |
| Cloud sync | Google Drive REST API, Dropbox API v2 (OAuth 2.0) |
| Formatting | `intl` |

## Features

- **Budgets** — monthly and off-budget budgets with categories, limits, and progress tracking
- **Expenses** — quick entry (also from any screen via `Ctrl+N`), category/budget/date filtering, CSV import/export
- **Home dashboard** — monthly KPIs (budget limit, spent this month, monthly goal), 60/40 progress, and a category split pie + ranking
- **Savings** — savings pots with a persistent history panel, leftover-to-pot moves, and goal tracking
- **Settings** — categories editor, cloud sync accounts, and data/backup management
- **Cloud sync** — optional Google Drive and/or Dropbox sync of the local CSV store
- Fully local / offline mode — sync is an explicit, user-triggered flow

## Desktop App (Windows + Linux)

The desktop build is a native Yubico Authenticator-style shell with web-app ergonomics — a
collapsible evergreen sidebar and a web-style workspace per tab. The mobile UI is untouched;
only the `presentation` layer branches by platform. See [DESKTOP.md](./DESKTOP.md) for the
full design plan (now fully implemented) and its reference screenshot.

| Area | Behavior |
| --- | --- |
| Window | 1120×740 default, 840×560 minimum, dark titlebar, bundled app icon |
| Sidebar | 256px expanded ↔ 72px icon-only rail, hamburger or `Ctrl+B` to toggle, auto-collapses on narrow windows, choice remembered across launches |
| Storage & Sync pill | Live stadium pill in the sidebar (`Google Drive · Synced`, `Dropbox · Syncing…`, `Local CSV · Offline`); click to sync or jump to Sync settings |
| Budgets | Responsive 1–3 column budget card grid, pinned to the top of the page, modal forms |
| Expenses | Web-style filter toolbar (`Ctrl+F` focuses search), sortable table with **drag-resizable, persisted columns** (double-click a handle to reset), pinned actions column, filtered total & count pill |
| Savings | Hero cards + responsive pot grid; the history panel is docked on wide windows (≥1100px) and opens as a dialog on narrow ones |
| Home | Equal-height KPI cards, month stepper, larger pie/ranking text |
| Settings | Sub-tabbed workspace: General · Categories · Cloud Sync · Data & Backups; tabs go icon-only under 760px |
| Dialogs & drawers | Centered 480px modal dialogs, 360px right-side drawers, shared `DesktopEmptyState` |

### Keyboard shortcuts (desktop)

| Shortcut | Action |
| --- | --- |
| `Ctrl+1..4` | Home / Budgets / Expenses / Savings |
| `Ctrl+,` | Settings |
| `Ctrl+B` | Collapse / expand the sidebar |
| `Ctrl+N` | Add expense |
| `F5` / `Ctrl+R` | Refresh / sync |
| `Ctrl+F` | Focus the Expenses search field |

## Getting Started

```sh
flutter pub get
flutter run -d <ios_device>      # iOS simulator/device
flutter run -d <android_id>      # Android emulator/device
```

### Linux desktop preview (no-root Fedora)

```sh
./tool/build_linux_preview.sh    # build / rebuild after code changes (no-root GTK3 RPM trick)
dart run tool/seed_test_data.dart  # optional: fill with sample data
./tool/run_linux_preview.sh      # launch it
```

## Development

```sh
flutter analyze                   # 0 errors / 0 warnings expected
dart format --set-exit-if-changed lib test
flutter test                      # 527 tests (unit + widget + 10 desktop suites)
```

- Desktop widget tests live in `test/desktop/` and exercise every desktop screen at
  840×560, 1280×800 and wide layouts (no-overflow guarantees).
- CI: analyze + tests on every push; desktop release builds on tags
  (`.github/workflows/build-desktop.yml`).

## Release Builds

```sh
flutter build apk --release
flutter build appbundle --release
flutter build ios --release
flutter build windows --release
flutter build linux --release
```

## Project Layout

```text
lib/
  app/          # bootstrap, router, adaptive shell (mobile bottom nav vs DesktopShell), theme
  core/         # cross-feature: storage, sync, secure storage, csv, shared widgets
    widgets/desktop/   # DesktopPageHeader, adaptive modal, side drawer, empty state
  features/
    budgets/  expenses/  goals/  home/  savings/  settings/  sync/
      data/         # repositories, CSV parsing, cloud clients
      domain/       # models, business logic
      presentation/ # widgets, providers, desktop_* screens for Windows/Linux
```

Desktop screens are `desktop_*.dart` files next to their mobile counterparts and are selected
by `AdaptiveAppShell` in `lib/app/router.dart` based on `TargetPlatform`.

## Documentation

| Doc | Contents |
| --- | --- |
| [AGENTS.md](./AGENTS.md) | Conventions, commands, testing strategy, things to avoid |
| [ARCHITECTURE.md](./ARCHITECTURE.md) | Layers, CSV storage, sync engine, platform-adaptive presentation |
| [DESKTOP.md](./DESKTOP.md) | Desktop design plan (implemented) — Yubico-style shell |
| [COMPONENTS.md](./COMPONENTS.md) | Shared + feature widget catalogue |
| [COLORS.md](./COLORS.md) | Evergreen / warm-neutral palette tokens |
| [SAVE.md](./SAVE.md) | Cloud save & sync safety design |
| [FLEXIBILITY-CLOUD-PROVIDERS.md](./FLEXIBILITY-CLOUD-PROVIDERS.md) | Adding new cloud providers |
