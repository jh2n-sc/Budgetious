# AGENTS.md

## Project Overview
Budgetious is a budgeting app for entering budgets and expenses to check and improve budgeting habits. It is iOS-first, Android-ready, and also ships as a desktop app for Windows and Linux from a single codebase. It is offline-first and stores data as local CSV files; optional cloud sync uses Google Drive and/or Dropbox. It has no backend of its own.

## Tech Stack
- **Flutter (Dart)** — single codebase targeting iOS, Android, Windows, and Linux
- **Riverpod** — state management and dependency injection
- **go_router** — declarative navigation
- **CSV** — `csv` package for reading/writing the local data files
- **path_provider** — cross-platform app documents directory for CSV storage
- **flutter_secure_storage** — OAuth tokens and secrets (Keychain/Keystore/libsecret)
- **Google Drive** — Google Sign-In + Drive REST API for cloud sync
- **Dropbox** — Dropbox API v2 (OAuth 2.0) for cloud sync
- **intl** — date/number/currency formatting
- **Testing** — `flutter_test`, `mocktail`, `integration_test`

## Setup Commands
```sh
# Bootstrap
flutter create budgetious
cd budgetious
flutter config --enable-linux-desktop --enable-windows-desktop
flutter pub get

# Linux desktop preview (no-root Fedora GTK3 build)
./tool/build_linux_preview.sh                            # build / rebuild after code changes
dart run tool/seed_test_data.dart                        # optional: fill with sample data
./tool/run_linux_preview.sh                              # launch desktop preview

# Mobile UI preview (phone-sized Linux window, no emulator needed)
./tool/run_mobile_preview.sh                             # instant 390x844 mobile UI preview
./tool/run_mobile_preview.sh --size 320x640              # narrow mobile layout stress test
./tool/run_mobile_preview.sh --rebuild                   # rebuild bundle then launch
./tool/run_mobile_preview.sh --seed                      # seed sample data then launch

# Run
flutter run -d linux          # desktop preview (when system GTK3 dev headers are installed)
flutter run -d <ios_device>   # iOS simulator/device
flutter run -d <android_id>   # Android emulator/device

# Quality gates
flutter analyze
dart format --set-exit-if-changed lib test
flutter test

# Release builds
flutter build apk --release
flutter build appbundle --release
flutter build ios --release
flutter build windows --release
flutter build linux --release
```

## Code Style
- Use `analysis_options.yaml` with `flutter_lints` (enable `strict` rules where they apply).
- Run `dart format` on save; keep lines formatted by the Dart formatter.
- Prefer `final` over `var`, use `const` constructors, and keep full null safety.
- Feature-first layout: `lib/features/<feature>/{data,domain,presentation}`.
- Immutable models with `copyWith`; derive view state via Riverpod providers.
- No business logic in widgets — keep it in providers/services.

## Testing
- Unit-test CSV parsing/export and budget/expense logic.
- Widget-test forms and list/table rendering.
- Use `mocktail` for fakes; never hit the network or cloud APIs in unit/widget tests.
- Cover critical flows with `integration_test` on a device/desktop target.
- CI: run `flutter analyze` + `flutter test` on every push; run release builds on tags.

## Things to avoid
- Writing files with hardcoded platform paths; always resolve via `path_provider`.
- Storing OAuth tokens or secrets unencrypted; use `flutter_secure_storage`.
- Assuming network availability; core budgeting flows must work fully offline.
- Hardcoding the CSV column layout; keep a schema version and migrate on read.
- Adding desktop-only plugins without verifying both Windows and Linux support.
- Mixing cloud-sync state with local state inside widgets.

## MCPs
None required for the app itself. No project-specific MCP servers are configured yet.
