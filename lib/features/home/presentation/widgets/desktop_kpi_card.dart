import 'package:budgetious/core/widgets/app_card.dart';
import 'package:flutter/material.dart';

/// The shared KPI card used by the desktop Home bento row.
///
/// Every desktop KPI (monthly budget, spend to date, monthly goal) renders with
/// this one layout so the cards in a row look identical: a rounded icon badge
/// beside a single-line label, the headline value, then an optional footer.
/// Cards are expected to be built inside an equal-height row, so the label,
/// value and footer keep the same vertical rhythm in every card.
class DesktopKpiCard extends StatelessWidget {
  const DesktopKpiCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.footer,
    this.trailing,
    this.iconBackground,
    this.iconForeground,
  });

  /// Glyph shown inside the 28px rounded badge.
  final IconData icon;

  /// Short caption beside the badge, e.g. `Monthly budget`.
  final String label;

  /// The primary figure, usually a `CurrencyText` or a `Text`. It is scaled
  /// down when the card is too narrow rather than wrapping.
  final Widget value;

  /// Optional supporting line under the value (a pill, a hint, a caption).
  final Widget? footer;

  /// Optional action pinned to the right of the label row, e.g. an edit button.
  final Widget? trailing;

  /// Badge colors; both default to the theme's primary container pair.
  final Color? iconBackground;
  final Color? iconForeground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final footer = this.footer;
    final trailing = this.trailing;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: iconBackground ?? scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: iconForeground ?? scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 10),
          DefaultTextStyle.merge(
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: value,
            ),
          ),
          if (footer != null) ...[const SizedBox(height: 8), footer],
        ],
      ),
    );
  }
}
