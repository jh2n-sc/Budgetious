# Budgetious

🍎 A budgeting app to enter budgets and expenses, then check and improve your budgeting habits.

- **iOS-first**, Android-ready, and desktop (Windows + Linux) from a single codebase
- **Offline-first** — all core flows work with no network
- **No backend** — data lives in local CSV files; optional cloud sync via Google Drive and/or Dropbox

## Tech Stack

| Area | Choice |
| --- | --- |
| UI + app framework | [Flutter](https://flutter.dev) (Dart) |
| State management | [Riverpod](https://riverpod.dev) |
| Navigation | [go_router](https://pub.dev/packages/go_router) |
| Local storage | CSV files via `path_provider` |
| Secrets/tokens | `flutter_secure_storage` |
| Cloud sync | Google Drive REST API, Dropbox API v2 (OAuth 2.0) |
| Formatting | `intl` |

## Features

- Enter and manage budgets and expenses
- Fully local / offline mode
- CSV import/export
- Optional sync with Google Drive and Dropbox

## Getting Started

```sh
flutter create budgetious
cd budgetious
flutter config --enable-linux-desktop --enable-windows-desktop
flutter pub get
flutter run -d linux          # desktop preview
```

## Development

```sh
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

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
  features/
    <feature>/
      data/       # repositories, CSV parsing, cloud clients
      domain/     # models, business logic
      presentation/ # widgets, providers
```

See [AGENTS.md](./AGENTS.md) for conventions, testing strategy, and things to avoid.
