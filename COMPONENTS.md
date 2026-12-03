# COMPONENTS.md

Shared UI components for Budgetious. Components are stateless where possible;
state and behavior come from Riverpod providers passed down as callbacks.

## Core / design-system

| Component | Purpose |
| --- | --- |
| `AppButton` | Primary/secondary/tertiary buttons with consistent sizing and disabled states |
| `AppTextField` | Form input with label, validation message, and focus styling |
| `AppCard` | Standard surface for grouping content |
| `AppDialog` | Confirmation and alert dialogs |
| `AppListTile` | Row used across budget/expense lists |
| `AppEmptyState` | Placeholder for empty lists and error states (mobile) |
| `AppLoadingIndicator` | Inline and full-screen loading states |
| `CurrencyText` | Formats amounts with `intl` currency/date helpers |
| `Tag/Chip` (`TagChip`) | Category and status chips |
| `IconColorPicker` | Color selection for categories |

## Core / desktop primitives (`lib/core/widgets/desktop/`)

Platform-agnostic building blocks used by every Windows/Linux screen. All of them
render on top of `DesktopSurfaceTokens` (canvas/sidebar/surface colors from the theme)
and keep the Yubico-style look of [DESKTOP.md](DESKTOP.md).

| Component | Purpose |
| --- | --- |
| `DesktopPageHeader` | Web-style page header: title, contextual controls and actions; compact-aware (icon-only actions, ellipsized labels) so it never overflows at the 840px window minimum |
| `showAdaptiveFormModal` / adaptive modal | Centered 480px modal dialog used by every desktop form; falls back to mobile bottom-sheet ergonomics on touch platforms |
| `DesktopSideDrawer` | 360px right-side drawer (Savings history); never shrinks the main pane below usable width |
| `DesktopEmptyState` | Large outlined muted-evergreen icon + calm title + optional inline CTA for empty desktop views |

## App shell

| Component | Purpose |
| --- | --- |
| `AdaptiveAppShell` (`lib/app/router.dart`) | Chooses the shell by `TargetPlatform`: desktop platforms get `DesktopShell`, mobile keeps the bottom-nav `HomeScreen` |
| `DesktopShell` / `DesktopSidebar` (`lib/app/desktop_shell.dart`) | Yubico-style sidebar: collapsible 256px ↔ 72px icon-only rail (hamburger or `Ctrl+B`), auto-collapse on narrow windows, choice persisted via `desktop_sidebar_state.dart`, stadium nav items, live Storage & Sync pill, bottom-pinned Settings, `Ctrl+1..4` / `Ctrl+,` / `Ctrl+N` / `F5` shortcuts |

## Feature components

### Home
- `DesktopKpiCard` — uniform KPI card (icon badge, label, value, footer slot) shared by the
  monthly-budget / spent-this-month / monthly-goal cards so all three match in height and style.
- `CategoryPieChart` / `CategoryRanking` — category split with optional larger desktop
  legend styles and chart size (defaults unchanged for mobile).
- `HomeProgressChart`, `HomeSummaryCards` — mobile dashboard pieces.

### Budgets
- `BudgetSummaryCard` — headline remaining vs spent for a budget.
- `BudgetProgressBar` — visual spend-vs-limit indicator, filled with the category color.
- `BudgetForm` — create/edit budget (name, category, amount, period).
- `BudgetList` — list of budgets with summary tiles.

### Expenses
- `DesktopExpenseTable` — desktop-only custom table: sticky sortable header,
  **drag-resizable columns** (`SystemMouseCursors.resizeColumn` handles), widths persisted to
  `shared_preferences` via `DesktopExpenseColumnWidths` (double-click a handle or use the
  toolbar `Reset columns` to restore defaults), pinned actions column, hover tint.
- `ExpenseTable` (mobile) — responsive table/rows on iOS/Android.
- `ExpenseForm` — create/edit an expense entry.
- `ExpenseListItem` — single expense row with category, amount, date.
- `ExpenseFilters` — filter by category, budget, search query, or date.

### Savings
- `SavingsPotCard` / `SavingsPotForm` — pot tiles and create/edit forms.
- `MoveLeftoverSheet` — move monthly leftover into a pot.

### Settings
- `CategoryManagerCard` / `CategoryEditorForm` — category CRUD (modal-based on desktop).
- `BudgetDataCard`, `BackupSettingsCard` — data import/export and backup controls.

### Sync
- `SyncStatusBadge` — offline / syncing / synced / error.
- `SyncSettingsPanel` / `SyncSection` — connect/disconnect Drive and Dropbox.
- `SyncConflictDialog` — surface merge conflicts for user resolution.

## Conventions

- Put a component in `lib/features/<feature>/presentation/widgets/` unless it is
  genuinely shared, then put it in `lib/core/widgets/`.
- Desktop-only shared primitives go in `lib/core/widgets/desktop/`; desktop screens are
  `desktop_*.dart` files next to their mobile counterparts.
- Prefer `const` constructors and `final` fields.
- No business logic in components — accept values and callbacks, let providers decide.
- One component per file, named after the widget.
- Add a widget test for each component's key states (empty, loading, error, populated).
- Desktop widgets must stay overflow-free at the 840×560 window minimum — cover the
  narrow and wide layouts in `test/desktop/`.
