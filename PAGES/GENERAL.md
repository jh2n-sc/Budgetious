# General UI

## 1. App bar contrast / separator
**Goal:** Give the top app bar clearer separation from the content below.
**Current (verified):** Home, Budgets, Expenses, and Sync each use a default
Material 3 `AppBar` (`lib/app/theme.dart` sets `useMaterial3: true`). There is no
divider, border, or elevation between the app bar and the body.
**To build:**
- Add a consistent app bar treatment (bottom divider/border or scrolled-under
  elevation), ideally centralized in `AppTheme` so all four tabs match.

## 2. Consistent "add" buttons (Budgets vs Expenses)
**Goal:** Make adding a budget and adding an expense look and behave the same.
**Current (verified):**
- Budgets: icon-only `FloatingActionButton` in
  `lib/features/budgets/presentation/budgets_screen.dart`.
- Expenses: `FloatingActionButton.extended` with an "Add expense" label in
  `lib/features/expenses/presentation/expenses_screen.dart`.
**To build:**
- Use the same FAB style on both screens. Recommended: extended FABs with labels
  ("Add budget" / "Add expense") plus tooltips.

## 3. Quick add expense
**Goal:** Add a faster way to record an expense.
**Current (verified):** Expenses are added only on the Expenses tab via FAB ->
modal `ExpenseForm` (amount, category, optional budget, date, note). No quick-add
path from Home.
**To build:**
- Add a quick-add action (for example, a Home screen FAB or action) that reuses
  `ExpenseForm` / `ExpenseController` and defaults sensible values (today, first
  category). Keep the full form for edits.

## 4. Card styling for flat elements
**Goal:** Reduce the "too flat" look by using the shared card component consistently.
**Current (verified):** `AppCard` exists at `lib/core/widgets/app_card.dart` and is
used by Home summary cards, `BudgetSummaryCard`, `ExpenseForm`, and Sync panels.
Still flat: `BudgetForm`, expense list rows, the expense filters bar, and Home
charts.
**To build:**
- Wrap the remaining flat surfaces in `AppCard` (or a matching card treatment)
  without moving business logic out of providers/services.

## 5. Visual polish pass
**Goal:** Make the UI more beautiful while keeping it functional.
**Current (verified):** Light/dark color schemes already exist
(`lib/app/theme.dart`); this item is open-ended refinement.
**To build:**
- Resolve items 1-4 first, then apply small polish (spacing, typography
  hierarchy, icon consistency) without changing behavior.
