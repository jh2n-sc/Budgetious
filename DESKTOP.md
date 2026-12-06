# Linux & Windows Desktop Plan — Yubico Authenticator / Web-App Style

> [!SUCCESS]
> **Status: fully implemented on `main`.** All four roadmap phases below are complete and
> verified (527 tests passing, Linux debug + release AOT builds, Windows runner scaffolded and
> wired into CI). A follow-up UX polish pass added: a collapsible sidebar (hamburger/`Ctrl+B`,
> persisted choice), an overflow-proof compact page header, drag-resizable persisted expense
> columns, top-aligned Budgets/Home canvases, an adaptive Savings history (docked ≥1100px,
> dialog below), uniform Home KPI cards with larger chart text, and icon-only Settings tabs
> under 760px. This document is kept as the original design reference.

## 1. Vision & Design Reference

Build a native **Linux** and **Windows** desktop experience for **Budgetious** modeled on **Yubico Authenticator**'s desktop interface and modern web-application ergonomics, while keeping **100% identical functionality, local CSV storage, cloud sync, and Riverpod business logic** as the mobile app — and leaving the existing **iOS / Android mobile UI untouched**.

![Yubico Authenticator desktop reference](docs/reference/yubico-authenticator-desktop.png)

> [!IMPORTANT]
> **Strict Architectural Invariant:** Per [AGENTS.md](AGENTS.md) and [ARCHITECTURE.md](ARCHITECTURE.md), zero business logic, CSV parsing, or cloud sync logic will be duplicated or moved into widgets. Desktop and mobile share every repository, model, and Riverpod provider; only the `presentation` layer branches by platform.

---

## 2. Visual Language: Translating Yubico Authenticator to Budgetious

Yubico Authenticator's desktop aesthetic maps naturally onto Budgetious's calm evergreen/warm-neutral palette in [COLORS.md](COLORS.md) and [theme.dart](lib/app/theme.dart):

| UI Element | Yubico Authenticator Pattern | Budgetious Desktop Adaptation |
| --- | --- | --- |
| **Window & Surfaces** | Deep dark right-hand canvas (`#111210`) contrasted against an olive-charcoal left rail (`#1B1E15`) with rounded right corners (`16px`). | **Dark:** Deep canvas (`#101210`) + evergreen-tinted sidebar (`#19201B`). **Light:** Crisp canvas (`#F3F6F3`) + soft sage sidebar (`#E7EFE9`), `BorderRadius.horizontal(right: Radius.circular(16))`. |
| **Sidebar Brand Header** | Centered bold `yubico` wordmark at top of rail. | Centered bold `budgetious` wordmark (`20sp`, tight tracking) at top of sidebar. |
| **Top Status Pill** | Full-bleed-left, stadium-right (`Radius.circular(999)`) bright sage-green pill (`USB / No YubiKey present`). | Flush-left, stadium-right **Storage & Sync Status Pill** (`Google Drive · Synced`, `Dropbox · Syncing…`, or `Local CSV · Offline`). Clicking syncs or jumps to Sync settings. |
| **Primary Nav Items** | Flush-left, stadium-right (`Radius.circular(28)`) items; active item uses a muted olive pill fill + filled icon; inactive items are transparent with hover tint. | Flush-left, stadium-right (`height: 48`, `margin: EdgeInsets.only(right: 12)`) items for **Home**, **Budgets**, **Expenses**, and **Savings** using `primaryContainer` when active. |
| **Pinned Bottom Footer** | `Settings` anchored at the very bottom of the left sidebar. | `Spacer()` pushes **Settings** to the bottom-left of the sidebar, separated from daily budgeting tabs. |
| **Center Empty States** | Large, calm, minimal outlined emblem in muted green + understated label (`Insert your YubiKey`). | `DesktopEmptyState` with a `64px` muted evergreen outlined icon + calm title + subtle inline CTA when a view has no items. |
| **Web-App Workspace** | No mobile `AppBar` or floating circular `FAB`; actions live in a clean top header bar and inline toolbars/dialogs. | `DesktopPageHeader` (title, contextual month/filter controls, and `+ Add Expense` CTA) + multi-column cards, sortable data tables, and centered modal dialogs. |

---

## 3. Architecture & Platform Routing Strategy

```mermaid
flowchart TD
    App["BudgetiousApp (app.dart)"] --> Router["GoRouter StatefulShellRoute (router.dart)"]
    Router --> ShellGate["AdaptiveAppShell"]
    ShellGate -->|"TargetPlatform.linux / windows"| DesktopShell["DesktopShell (Yubico Left Sidebar + Web Workspace)"]
    ShellGate -->|"TargetPlatform.iOS / android"| MobileShell["HomeScreen (Mobile Bottom Nav Bar)"]

    DesktopShell --> RouteGate["Platform-Adaptive Feature Screens"]
    MobileShell --> RouteGate

    RouteGate --> Providers["Shared Riverpod Providers & Controllers"]
    Providers --> DomainData["Shared Domain Models, CSV Store & Cloud Sync"]
```

### Platform Resolution Without Breaking Mobile Tests
- Introduce `lib/core/platform/app_layout_mode.dart` exposing `appLayoutModeProvider`:
  - Defaults to `AppLayoutMode.desktop` when `defaultTargetPlatform == TargetPlatform.linux || defaultTargetPlatform == TargetPlatform.windows`, and `AppLayoutMode.mobile` on `iOS`/`android`.
  - Because `flutter test` defaults `defaultTargetPlatform` to `TargetPlatform.android`, **every existing mobile widget test** ([navbar_and_text_scale_test.dart](test/app/navbar_and_text_scale_test.dart), [fab_consistency_test.dart](test/app/fab_consistency_test.dart), `modal_sheet_forms_test.dart`, etc.) continues running against the mobile UI without modification, while desktop widget tests override `appLayoutModeProvider` (or `debugDefaultTargetPlatformOverride = TargetPlatform.linux`).
- Keep a single `GoRouter` definition in [router.dart](lib/app/router.dart) with the same 5 `StatefulShellBranch` routes (`/`, `/budgets`, `/expenses`, `/savings`, `/settings`).

### Shared Desktop Presentation Primitives (`lib/core/widgets/desktop/`)
1. **`DesktopShell`** — Fixed `256px` Yubico-style sidebar + `Expanded` right content canvas + global desktop `CallbackShortcuts`.
2. **`DesktopSidebar`** — Wordmark, top Storage/Sync stadium pill, primary flush-left stadium nav items (`Home`, `Budgets`, `Expenses`, `Savings`), and bottom-pinned `Settings`.
3. **`DesktopPageHeader`** — Web-app workspace header bar (`height: 64`, title + optional subtitle, middle/right slot for month switcher or search, refresh button replacing touch `RefreshIndicator`, and primary `+ Add Expense` button).
4. **`AdaptiveModal` (`showAdaptiveFormModal`)** — Opens forms inside a centered, constrained `Dialog` (`maxWidth: 480`, `BorderRadius.circular(16)`, header + `×` close button, `Esc` dismiss) on desktop, while delegating to `showModalBottomSheet` on mobile. Reuse existing form widgets (`ExpenseForm`, `BudgetForm`, `SavingsPotForm`, `MoveLeftoverSheet`, `CategoryEditorForm`, `ExpenseFiltersDialog`) without duplicating validation or form state!
5. **`DesktopSideDrawer`** — Slide-over / persistent right-side panel (`width: 360`) for inspector/history views such as `SavingsHistorySheet`.
6. **`DesktopEmptyState`** — Yubico Authenticator-inspired centered minimalist emblem + caption.

---

## 4. Screen-by-Screen Feature Parity & Desktop Web-App Layouts

Every feature available on mobile is preserved on desktop with mouse/keyboard-first web-app ergonomics:

| Screen | Mobile UI (Preserved on iOS/Android) | Desktop Web-App UI (Linux & Windows) | Shared Providers / Actions |
| --- | --- | --- | --- |
| **1. Home** ([home_dashboard_screen.dart](lib/features/home/presentation/home_dashboard_screen.dart)) | `AppBar` + `_MonthNavigator` + vertical `ListView` of cards + circular `AddExpenseFab` + pull-to-refresh. | **Header:** `"Home"` + inline `< Month YYYY >` stepper + `"Today"` jump button + `Refresh` icon + `+ Add Expense`.<br>**Bento Grid (`maxWidth: 1280`):**<br>• **Top KPI Row (3 columns):** `BudgetLimitCard`, `SpendTrendCard`, `MonthlyGoalCard` (with quick edit).<br>• **Main Analytics Split (2 columns, 60/40):** Left: `HomeProgressChart` (daily spend vs ceiling/goal + category selector). Right: `CategoryPieChart` + scrollable `CategoryRanking`. | `homeDashboardProvider`, `homeSelectedMonthProvider`, `homeMonthBoundsProvider`, `goalForMonthProvider`, `syncOnStartup()`. |
| **2. Budgets** ([budgets_screen.dart](lib/features/budgets/presentation/budgets_screen.dart)) | `AppBar` + `MonthlyGoalCard` + full-width `Add budget` button + 1-column `BudgetList` + bottom-sheet forms + `AddExpenseFab`. | **Header:** `"Budgets"` + inline Monthly Goal badge/edit button + secondary `+ Add Expense` + primary `+ Add Budget`.<br>**Workspace:** Responsive 2–3 column card grid (`maxCrossAxisExtent: 420`) of `BudgetSummaryCard`s (`Monthly` and `Off-budget`) with hover/inline `Add money`, `Edit`, and `Delete` actions; forms open in centered modal dialogs. | `budgetSummariesProvider`, `currentBudgetMonthProvider`, `goalControllerProvider`, `budgetRepositoryProvider`. |
| **3. Expenses** ([expenses_screen.dart](lib/features/expenses/presentation/expenses_screen.dart)) | `AppBar` + search/filter bottom sheet + `Total` card + swipeable `Dismissible` list + `AddExpenseFab`. | **Header:** `"Expenses"` + `+ Add Expense` (`Ctrl+N`).<br>**Web Filter Toolbar:** Inline search input (`Ctrl+F`), inline Category, Budget, and Date-range dropdown chips + `Reset`, alongside a compact **Filtered Total & Count** summary pill.<br>**Data Table:** Enhanced full-width `DesktopExpenseTable` inside a bordered surface card with sticky headers, **sortable columns** (Date, Title, Category, Budget, Amount), row hover highlight, click-to-edit dialog, and explicit row `Edit` / `Delete` icon buttons (no touch-only swipe). | `filteredExpensesProvider`, `filteredTotalProvider`, `expenseFiltersProvider`, `expenseControllerProvider`. |
| **4. Savings** ([savings_screen.dart](lib/features/savings/presentation/savings_screen.dart)) | `AppBar` (with History sheet icon) + `Add pot` button + 1-column `Total`, `Leftover`, and pot cards + bottom sheets. | **Header:** `"Savings"` + `History` panel toggle + secondary `+ Add Expense` + primary `+ Add Pot`.<br>**Split Workspace:**<br>• **Main Pane:** 2-column hero row (`Total Savings` + `Available Leftover` with `Move` modal) above a 2–3 column grid of `SavingsPotCard`s (`Add money`, `Move out` [deduct or transfer to budget], `Delete`).<br>• **Right Side Panel (`360px`):** Persistent (on `>= 1120px`) or collapsible **Savings History** feed. | `savingsPotsProvider`, `availableLeftoverProvider`, `savingsTransactionsProvider`, `savingsControllerProvider`. |
| **5. Settings** ([settings_screen.dart](lib/features/settings/presentation/settings_screen.dart)) | Single-column scrolling stack of 7 cards. | **Pinned at bottom of Yubico sidebar.**<br>**Web-App Sectioned / 2-Column Layout (`maxWidth: 1040`):** Sub-navigation tabs or 2-column grouped panels:<br>• **General:** Currency, Appearance (`System`/`Light`/`Dark`), Month Start Day (`1–31`).<br>• **Categories:** Category list/grid + centered `CategoryEditorForm` dialog.<br>• **Cloud Sync:** Status card + `Sync now`, Conflict viewer dialog, Google Drive / Dropbox OAuth (`http://localhost:8899/oauth`).<br>• **Data & Backups:** Whole-app `.zip` Import/Export + Pre-sync Snapshots manager. | `settingsControllerProvider`, `categoryControllerProvider`, `syncControllerProvider`, `appDataArchiveServiceProvider`, `backupServiceProvider`. |

---

## 5. Native Desktop Runners, Windowing & Ergonomics

### 5.1 Linux Runner (`linux/`)
> [!WARNING]
> Currently, [my_application.cc](linux/runner/my_application.cc#L25-L26) hardcodes a mobile portrait window (`390×844`) with `gtk_window_set_resizable(window, FALSE)`. This must be updated for a real desktop app.

- Update [my_application.cc](linux/runner/my_application.cc):
  - Set default window size to **`1120×740`** and `gtk_window_set_resizable(window, TRUE)`.
  - Configure `GdkGeometry` (`GDK_HINT_MIN_SIZE`) to enforce a minimum window size of **`840×560`** so the `256px` sidebar + workspace never clip.
  - Enable `GtkHeaderBar` (`gtk_header_bar_new()`, `gtk_header_bar_set_show_close_button(..., TRUE)`) on GNOME/Wayland/X11 so the native window chrome matches the clean dark titlebar in the Yubico Authenticator screenshot, with standard window-decoration fallback on non-CSD desktops.
  - Wire [tool/branding/logo.png](tool/branding/logo.png) as the GTK window/application icon and add a `.desktop` launcher metadata template under `linux/`.
- Keep [build_linux_preview.sh](tool/build_linux_preview.sh) and [run_linux_preview.sh](tool/run_linux_preview.sh) compatible (already links `gtk3-devel` and `libsecret-devel` for `flutter_secure_storage`).

### 5.2 Windows Runner (`windows/`)
- ~~`windows/` is not yet generated in the repository.~~ **Done — the `windows/` runner is
  committed** (`main.cpp`, `win32_window.cpp`, `Runner.rc`, `app_icon.ico`) and consumed
  directly by CI. The configuration below is what it implements:
  ```sh
  flutter config --enable-windows-desktop
  flutter create --platforms=windows --project-name=budgetious .
  ```
- Update `windows/runner/main.cpp` and `windows/runner/win32_window.cpp`:
  - Set initial window dimensions to **`1120×740`** and window title to `"Budgetious"`.
  - Handle `WM_GETMINMAXINFO` to enforce a minimum size of **`840×560`** (DPI-scaled).
  - Enable `DWMWA_USE_IMMERSIVE_DARK_MODE` on Windows 10/11 so the native titlebar matches dark/system themes cleanly like Yubico Authenticator on Windows.
  - Keep `windows/runner/resources/app_icon.ico` bundled and set version/product metadata in `windows/runner/Runner.rc`.
- **Plugin Compatibility Audit (Windows + Linux):**
  - All current dependencies in [pubspec.yaml](pubspec.yaml) (`path_provider`, `flutter_secure_storage` [DPAPI on Windows, `libsecret` on Linux], `shared_preferences`, `file_picker`, `url_launcher`, `http`, `csv`, `archive`, `crypto`) natively support both Windows and Linux with **zero new third-party native plugins required**.
  - Guard `app_links` (mobile deep-link OAuth) so desktop continues exclusively using [oauth_loopback_server.dart](lib/features/sync/data/oauth_loopback_server.dart) (`http://localhost:8899/oauth`).

### 5.3 Keyboard Shortcuts, Focus & Pointer Polish
- Register desktop-wide shortcuts in `DesktopShell`:
  - `Ctrl+N`: Open **Add Expense** modal from any screen
  - `Ctrl+1` / `Ctrl+2` / `Ctrl+3` / `Ctrl+4`: Navigate to **Home**, **Budgets**, **Expenses**, **Savings**
  - `Ctrl+,`: Navigate to **Settings**
  - `Ctrl+F` (when on Expenses): Focus the search input
  - `F5` / `Ctrl+R`: Refresh local providers & trigger non-blocking sync check
  - `Esc`: Close active modal dialog or side drawer
- Ensure desktop `Scrollbar` visibility, `MouseRegion` hover states, `SystemMouseCursors.click` on interactive cards/rows, and 3:1 `focus` ring outlines per [ui/COLORS.md](ui/COLORS.md).

---

## 6. Phased Implementation Roadmap

### Phase 1 — Native Desktop Windowing & Platform Foundation
1. Scaffold `windows/` runner (`flutter create --platforms=windows .`), apply `1120×740` default size, `840×560` min-size, dark titlebar support, and [app_icon.ico](windows/runner/resources/app_icon.ico).
2. Update [my_application.cc](linux/runner/my_application.cc) on Linux from `390×844` fixed to `1120×740` resizable (`min 840×560`) with `GtkHeaderBar` and app icon.
3. Add `lib/core/platform/app_layout_mode.dart` (`AppLayoutMode`, `appLayoutModeProvider`) and desktop surface/sidebar color tokens in [theme.dart](lib/app/theme.dart) (`ThemeExtension<DesktopSurfaceTokens>`).

### Phase 2 — Yubico Authenticator Shell & Shared Desktop Widgets
1. Build `DesktopSidebar` and `DesktopShell` in `lib/app/desktop_shell.dart`:
   - `budgetious` wordmark header.
   - Stadium-right **Storage & Sync Status Pill** wired to `syncControllerProvider`.
   - Flush-left stadium navigation items (`Home`, `Budgets`, `Expenses`, `Savings`) + bottom-pinned `Settings`.
   - Global keyboard shortcuts (`Ctrl+1..4`, `Ctrl+,`, `Ctrl+N`, `F5`).
2. Update [router.dart](lib/app/router.dart) shell builder to render `DesktopShell` when `AppLayoutMode.desktop` and [HomeScreen](lib/app/home_screen.dart) when `AppLayoutMode.mobile`.
3. Create `lib/core/widgets/desktop/` primitives: `DesktopPageHeader`, `AdaptiveModal` (`showAdaptiveFormModal`), `DesktopSideDrawer`, and `DesktopEmptyState`.

### Phase 3 — Desktop Web-App Feature Views (Full Functional Parity)
1. **Home:** Create `lib/features/home/presentation/desktop_home_screen.dart` (3-column KPI row + 60/40 progress chart & category breakdown grid + header month stepper); branch in `HomeDashboardScreen` by `AppLayoutMode`.
2. **Budgets:** Create `lib/features/budgets/presentation/desktop_budgets_screen.dart` (header goal pill + 2–3 column budget card grid + centered modal `BudgetForm` & amount dialog).
3. **Expenses:** Create `lib/features/expenses/presentation/desktop_expenses_screen.dart` + upgrade [expense_table.dart](lib/features/expenses/presentation/widgets/expense_table.dart) with column sorting (Date, Title, Category, Budget, Amount), sticky header, inline web filter bar, hover actions (`Edit` / `Delete`), and centered modal `ExpenseForm`.
4. **Savings:** Create `lib/features/savings/presentation/desktop_savings_screen.dart` (hero summary row + multi-column pot grid + persistent/collapsible right-side `SavingsHistoryPanel` + centered modal forms).
5. **Settings:** Create `lib/features/settings/presentation/desktop_settings_screen.dart` (sub-tabbed or 2-column web-app settings panels for General, Categories, Cloud Sync, and Data & Backups).

### Phase 4 — Automated Tests, Polish & Cross-Platform Build Verification
1. Verify all existing mobile unit and widget tests pass unchanged (`flutter test`).
2. Add comprehensive desktop widget tests under `test/desktop/`:
   - `desktop_shell_test.dart` — Yubico sidebar structure, sync status pill states, stadium active highlight, bottom-pinned Settings, route switching, and keyboard shortcuts.
   - `adaptive_modal_test.dart` — centered `Dialog` on Linux/Windows vs `BottomSheet` on iOS/Android.
   - `desktop_home_screen_test.dart`, `desktop_budgets_screen_test.dart`, `desktop_expenses_screen_test.dart` (sorting, inline filtering, edit/delete), `desktop_savings_screen_test.dart` (history side-panel + pot actions), `desktop_settings_screen_test.dart`.
3. Run quality gates and Linux desktop build:
   ```sh
   flutter analyze
   dart format --set-exit-if-changed lib test
   flutter test
   ./tool/build_linux_preview.sh
   ```
4. Update [.github/workflows/build-desktop.yml](.github/workflows/build-desktop.yml) to run `flutter analyze` + `flutter test` alongside `flutter build linux --release` and `flutter build windows --release` (using the committed `windows/` runner directly).

---

## 7. Confirmed Design Decisions

1. **Top Sidebar Status Pill (matching Yubico's green `USB` pill):**
   - **Confirmed:** Show live **Storage & Cloud Sync status** (`Google Drive · Synced`, `Dropbox · Syncing…`, or `Local CSV · Offline`; clicking triggers `syncNow()` when connected, or navigates to Settings → Cloud Sync when unconnected).
2. **Create/Edit Forms on Desktop:**
   - **Confirmed:** Open forms (`Add Expense`, `Add Budget`, `Add Pot`, `Edit Category`, `Move Leftover`, `Move From Pot`, amount prompts) in **centered constrained Modal Dialogs** (`maxWidth: 480`), and use a **right-side panel** (`360px` wide) for `Savings History`.
3. **Settings Layout on Desktop:**
   - **Confirmed:** Sub-navigation tabs inside Settings (`General` | `Categories` | `Cloud Sync` | `Data & Backups`) for a clean, zero-clutter Yubico/web-app feel.
