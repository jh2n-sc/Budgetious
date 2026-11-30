# Settings

> There is no dedicated Settings screen/route yet; the Sync tab currently hosts
> only cloud-account settings via `SyncSettingsPanel`. This page describes a
> future Settings area.

## 1. Pre-sync local backup
**Goal:** Offer a setting that backs up local CSV files before saving to cloud,
with a strategy choice and a maximum backup count.
**Current (verified):** No backup mechanism exists. `SyncController.syncNow`
(`lib/features/sync/presentation/providers.dart`) merges and writes local and
remote files in place with no pre-sync snapshot.
**To build:**
- Add a backup setting (on/off), a strategy choice (for example, timestamped local
  snapshot), and a configurable maximum number of retained backups.
- Run the backup inside `syncNow` before the merge/upload step.

## 2. Currency choice
**Goal:** Let the user choose the display currency (for example, ₱ peso, ¥ yen).
**Current (verified):** `CurrencyText` (`lib/core/widgets/currency_text.dart`)
defaults to USD and only maps USD/EUR/GBP symbols; no peso/yen and no currency
setting/provider. `SpendTrendCard` hardcodes `$` in its compact format.
**To build:**
- Add a persisted currency setting/provider.
- Extend `CurrencyText` symbol mapping (PHP `₱`, JPY `¥`, and others) and route all
  currency formatting, including `SpendTrendCard`, through the selected currency.

## 3. Light/dark theme and appearance
**Goal:** Let the user customize appearance (light/dark, and optionally an accent
color).
**Current (verified):** `AppTheme` (`lib/app/theme.dart`) defines light/dark
`ColorScheme`s; the app uses `ThemeMode.system` (`lib/app/app.dart`) with no
preference UI.
**To build:**
- Add a persisted theme-mode setting (System/Light/Dark) wired into
  `MaterialApp.router.themeMode`.
- Optionally add accent/color customization on top of the existing color scheme.

## 4. Add/edit categories with icon and color
**Goal:** Allow creating and editing categories with a user-chosen icon and color.
**Current (verified):** `Category` supports `icon` and `colorValue`
(`lib/core/domain/category.dart`); `CategoryIcons` provides 6 icon keys
(`lib/core/domain/category_icons.dart`). `CategoryRepository`
(`lib/features/expenses/data/category_repository.dart`) only fetches categories —
no save/delete, and no category editor UI.
**To build:**
- Add category save/delete to the repository.
- Add a category editor UI (name, icon picker, color picker) exposed from the new
  Settings area.
