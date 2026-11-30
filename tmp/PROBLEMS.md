# Problems — Execution Plan

Verified against the codebase on 2026-11-30. This file is the working plan; the authoritative copy lives at `~/.commandcode/plans/problems-execution-plan.md`.

## Verified root causes

- **Leftover doubles / never zeroes**: leftover is derived from budgets + expenses and never persisted, so moving it does not reduce the next computation; moving into a budget also raises the recurring budget.
- **No split/delegate**: the move sheet supports one target and always moves the full amount.
- **No accumulation**: nothing persists unsaved leftover across months.
- **No pot color/icon**: `SavingsPot`/`savings.csv` have no `colorValue`/`icon`.
- **No goal line**: the Home progress chart only draws ceiling/current/last.
- **Sync auth**: Drive/Dropbox clients are stubs; `connect` only checks for a stored token.
- **Refresh**: only Home has `RefreshIndicator`; Home/Expenses/Savings have refresh buttons; Budgets has neither.
- **Dark theme**: dark surface is `#1D2620`, not near-black.

## Decisions

- Sync: **full OAuth flow** (browser auth, token exchange, Drive/Dropbox I/O).
- Leftover → budget: **one-time credit** (does not raise the recurring budget).

## Workstreams

1. **Leftover pool + splitting + accumulation + one-time budget credits**
   - Persist `leftovers.csv` (`LeftoverPool`: last closed month + available).
   - `availableLeftoverProvider` closes completed months into the pool (ceiling − month spend, floored at 0).
   - `LeftoverController.moveLeftover(allocations)` subtracts from the pool and applies targets.
   - Rewrite `MoveLeftoverSheet` for multi-target amounts.
   - Persist `budget_credits.csv` (`BudgetCredit`) and include credits in `BudgetSummary.remaining/ratio/over-budget` without changing recurring `Budget.amount`.
2. **Savings pot color + icon**
   - Add `colorValue`/`icon` to `SavingsPot` and `savings.csv` (legacy-safe).
   - Extract a reusable `IconColorPicker`; use it in category editor and pot form.
3. **Monthly goal line** in `HomeProgressChart` (distinct color, global goal only).
4. **Cloud sync full OAuth + Drive/Dropbox I/O**
   - Add `http`, `url_launcher`, `crypto`, `app_links`.
   - OAuth config via dart-define; loopback redirect on desktop; Android deep link.
   - Implement `authorize()` on both clients and real `download`/`upload`.
5. **Pull-to-refresh** replaces refresh buttons on Home, Expenses, Savings, and adds it to Budgets.
6. **Dark theme** near-black surface, green primary.

## Files

See `~/.commandcode/plans/problems-execution-plan.md` for the full create/modify/test matrix and verification steps.
