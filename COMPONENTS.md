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
| `AppEmptyState` | Placeholder for empty lists and error states |
| `AppLoadingIndicator` | Inline and full-screen loading states |
| `CurrencyText` | Formats amounts with `intl` currency/date helpers |
| `Tag/Chip` | Category and status chips |

## Feature components

### Budgets
- `BudgetSummaryCard` — headline remaining vs spent for a budget.
- `BudgetProgressBar` — visual spend-vs-limit indicator.
- `BudgetForm` — create/edit budget (name, category, amount, period).
- `BudgetList` — list of budgets with summary tiles.

### Expenses
- `ExpenseForm` — create/edit an expense entry.
- `ExpenseListItem` — single expense row with category, amount, date.
- `ExpenseTable` (desktop) — responsive table on Windows/Linux.
- `ExpenseFilters` — filter by category, date range, or budget.

### Sync
- `SyncStatusBadge` — offline / syncing / synced / error.
- `SyncSettingsPanel` — connect/disconnect Drive and Dropbox.
- `SyncConflictDialog` — surface merge conflicts for user resolution.

## Conventions

- Put a component in `lib/features/<feature>/presentation/widgets/` unless it is
  genuinely shared, then put it in `lib/core/widgets/`.
- Prefer `const` constructors and `final` fields.
- No business logic in components — accept values and callbacks, let providers decide.
- One component per file, named after the widget.
- Add a widget test for each component's key states (empty, loading, error, populated).
