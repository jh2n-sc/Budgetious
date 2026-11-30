# Data import/export (not a page)

> Cross-cutting data concerns; not tied to a single screen.

## 1. CSV import/export on the Sync page
**Goal:** Add a way to import/export the user's existing data as CSV directly from
the Sync page, instead of only through cloud sync.
**Current (verified):** The Sync screen
(`lib/features/sync/presentation/sync_screen.dart`) only shows cloud
connect/disconnect and "Sync now". There is no CSV import/export there. Budgets has
its own CSV import/export, but it lives on the Budgets screen.
**To build:**
- Add a CSV import/export option on the Sync page for the local CSV files
  (budgets, expenses, categories).
- Reuse the existing CSV encode/decode logic rather than duplicating it.

## 2. File picker for budget import/export
**Goal:** Use a real file picker for budget import/export instead of the current
folder-based flow.
**Current (verified):** `BudgetCsvService`
(`lib/features/budgets/data/budget_csv_service.dart`) imports by listing `.csv`
files in an `imports/` directory and exports to a timestamped file in an
`exports/` directory. The Budgets screen
(`lib/features/budgets/presentation/budgets_screen.dart`) surfaces this via a menu,
not a native file picker.
**To build:**
- Replace the folder-based import/export with a native file picker (open/save)
  for `.csv` files, keeping the same `encode`/`decode` logic.
