import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/expense.dart';
import '../providers.dart';

/// Distance from a row card's trailing edge to the right edge of its amount:
/// the tile's right padding (8) plus the compact delete action (40) and the
/// gap before it (8).
///
/// Summary cards above the list reserve the same width so every amount lines
/// up in one column.
const double expenseAmountColumnInset = 56;

class ExpenseListItem extends ConsumerWidget {
  const ExpenseListItem({
    super.key,
    required this.expense,
    required this.categoryLabel,
    this.budgetLabel,
    this.onTap,
    this.onDelete,
  });

  final Expense expense;
  final String categoryLabel;
  final String? budgetLabel;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = DateFormat.yMMMd().format(expense.spentAt);
    final title = expense.title?.trim();
    final note = expense.note?.trim();
    final hasTitle = title != null && title.isNotEmpty;
    final hasNote = note != null && note.isNotEmpty;
    final titleText = hasTitle ? title : categoryLabel;
    final metaParts = <String>[
      if (hasTitle) categoryLabel,
      date,
      if (budgetLabel != null && budgetLabel!.isNotEmpty) budgetLabel!,
    ];

    final category = _findCategory(ref, expense.categoryId);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = category == null
        ? scheme.primaryContainer
        : CategoryIcons.colorFor(category.colorValue);
    final foreground = category == null
        ? scheme.onPrimaryContainer
        : CategoryIcons.onColor(background);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: 16,
          top: 12,
          end: 8,
          bottom: 12,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: background,
              child: Icon(
                category == null
                    ? Icons.receipt_long_outlined
                    : CategoryIcons.iconFor(category.icon),
                size: 20,
                color: foreground,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          titleText,
                          style: theme.textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      CurrencyText(amount: expense.amount),
                      if (onDelete != null) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Delete expense',
                          iconSize: 20,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: onDelete,
                          style: IconButton.styleFrom(
                            minimumSize: const Size(40, 40),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      ] else
                        const SizedBox(width: 8),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    metaParts.join(' • '),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (hasNote) ...[
                    const SizedBox(height: 2),
                    _NotePreviewText(
                      note: note,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Category? _findCategory(WidgetRef ref, String categoryId) {
    final categories = ref.watch(expenseCategoriesProvider).valueOrNull;
    if (categories == null) {
      return null;
    }
    for (final category in categories) {
      if (category.id == categoryId) {
        return category;
      }
    }
    return null;
  }
}

/// Renders a two-line note preview that always shows an ellipsis (`…`) when
/// content is truncated—including when truncation happens at an explicit
/// newline, where Flutter's `TextOverflow.ellipsis` otherwise omits it.
class _NotePreviewText extends StatelessWidget {
  const _NotePreviewText({required this.note, required this.style});

  final String note;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final normalized = note.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (!normalized.contains('\n')) {
      return Text(
        normalized,
        style: style,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    final lines = normalized
        .split('\n')
        .map((line) => line.trimRight())
        .where((line) => line.trim().isNotEmpty)
        .toList();
    if (lines.length <= 1) {
      return Text(
        lines.isEmpty ? normalized : lines.first,
        style: style,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
        final firstLinePainter = TextPainter(
          text: TextSpan(text: lines.first, style: effectiveStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 2,
        )..layout(maxWidth: constraints.maxWidth);

        final String displayText;
        if (firstLinePainter.didExceedMaxLines) {
          displayText = lines.first;
        } else if (firstLinePainter.computeLineMetrics().length >= 2) {
          displayText = _appendEllipsis(lines.first);
        } else if (lines.length > 2) {
          displayText = '${lines[0]}\n${_appendEllipsis(lines[1])}';
        } else {
          displayText = '${lines[0]}\n${lines[1]}';
        }

        return Text(
          displayText,
          style: style,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }

  static String _appendEllipsis(String value) {
    final trimmed = value.trimRight();
    return trimmed.endsWith('…') ? trimmed : '$trimmed…';
  }
}
