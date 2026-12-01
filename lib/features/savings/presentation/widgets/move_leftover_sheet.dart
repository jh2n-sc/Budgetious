import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/leftover_pool.dart';
import '../../domain/savings_pot.dart';
import '../providers.dart';

/// Splits the available leftover across multiple savings pots and budgets.
class MoveLeftoverSheet extends ConsumerStatefulWidget {
  const MoveLeftoverSheet({
    super.key,
    required this.available,
    required this.pots,
    required this.budgets,
  });

  final double available;
  final List<SavingsPot> pots;
  final List<Budget> budgets;

  @override
  ConsumerState<MoveLeftoverSheet> createState() => _MoveLeftoverSheetState();
}

class _MoveLeftoverSheetState extends ConsumerState<MoveLeftoverSheet> {
  /// Maximum number of target rows per move. More can be moved with
  /// additional moves.
  static const int maxRows = 3;

  final List<_AllocationRow> _rows = [_AllocationRow()];
  bool _busy = false;

  Map<String, String> _targets() {
    return {
      for (final pot in widget.pots) 'pot:${pot.id}': 'Savings · ${pot.name}',
      for (final budget in widget.budgets)
        'budget:${budget.id}': 'Budget · ${budget.name}',
    };
  }

  double get _allocated {
    var total = 0.0;
    for (final row in _rows) {
      total += double.tryParse(row.amountController.text.trim()) ?? 0;
    }
    return total;
  }

  void _addRow() {
    if (_rows.length >= maxRows) {
      return;
    }
    setState(() => _rows.add(_AllocationRow()));
  }

  void _removeRow(int index) {
    if (_rows.length == 1) {
      return;
    }
    setState(() {
      _rows.removeAt(index).dispose();
    });
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _move() async {
    if (_busy) {
      return;
    }
    final allocations = <LeftoverAllocation>[];
    for (final row in _rows) {
      final target = row.target;
      final amount = double.tryParse(row.amountController.text.trim());
      if (target == null || amount == null || amount <= 0) {
        continue;
      }
      final separator = target.indexOf(':');
      final kind = target.substring(0, separator);
      final id = target.substring(separator + 1);
      allocations.add(
        LeftoverAllocation(
          targetType: kind == 'pot'
              ? LeftoverTargetType.pot
              : LeftoverTargetType.budget,
          targetId: id,
          amount: amount,
        ),
      );
    }

    if (allocations.isEmpty) {
      return;
    }
    final total = allocations.fold<double>(0, (sum, a) => sum + a.amount);
    if (total > widget.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Total exceeds the available leftover.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(leftoverControllerProvider).moveLeftover(allocations);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not move leftover: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final targets = _targets();
    final hasTargets = targets.isNotEmpty;
    final remaining = widget.available - _allocated;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: AppCard(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Move leftover', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text('Available: ', style: theme.textTheme.bodyMedium),
                  CurrencyText(
                    amount: widget.available,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                remaining < 0
                    ? 'Not enough leftover available'
                    : 'Remaining to allocate: ${remaining.toStringAsFixed(2)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: remaining < 0 ? FontWeight.w600 : FontWeight.w400,
                  color: remaining < 0
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              if (!hasTargets)
                Text(
                  'Create a savings pot or budget first.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                for (var i = 0; i < _rows.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _AllocationRowEditor(
                      index: i,
                      row: _rows[i],
                      targets: targets,
                      onChanged: () => setState(() {}),
                      onRemove: _rows.length > 1 ? () => _removeRow(i) : null,
                    ),
                  ),
              if (hasTargets) ...[
                if (_rows.length < maxRows)
                  TextButton.icon(
                    onPressed: _addRow,
                    icon: const Icon(Icons.add),
                    label: const Text('Add another target'),
                  )
                else
                  Text(
                    'Up to $maxRows targets per move. '
                    'Move again for the remainder.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              AppButton(
                label: _busy ? 'Moving…' : 'Move leftover',
                icon: Icons.savings_outlined,
                expanded: true,
                onPressed: widget.available > 0 &&
                        hasTargets &&
                        !_busy &&
                        remaining >= 0
                    ? _move
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllocationRow {
  final amountController = TextEditingController();
  String? target;
  bool disposed = false;

  void dispose() {
    if (!disposed) {
      amountController.dispose();
      disposed = true;
    }
  }
}

class _AllocationRowEditor extends StatelessWidget {
  const _AllocationRowEditor({
    required this.index,
    required this.row,
    required this.targets,
    required this.onChanged,
    this.onRemove,
  });

  final int index;
  final _AllocationRow row;
  final Map<String, String> targets;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            value: row.target,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Move into',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final entry in targets.entries)
                DropdownMenuItem(
                  value: entry.key,
                  child: Text(
                    entry.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              row.target = value;
              onChanged();
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: AppTextField(
            label: 'Amount',
            controller: row.amountController,
            hintText: '0.00',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => onChanged(),
          ),
        ),
        if (onRemove != null)
          IconButton(
            tooltip: 'Remove target',
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: onRemove,
          ),
      ],
    );
  }
}
