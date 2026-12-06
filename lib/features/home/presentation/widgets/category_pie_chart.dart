import 'dart:math' as math;

import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';

class PieSlice {
  const PieSlice({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;
}

/// Below this card width the donut stacks above its legend.
const double _stackedLayoutBreakpoint = 320;

/// Pie chart of current-month spending grouped by category.
class CategoryPieChart extends StatelessWidget {
  const CategoryPieChart({
    super.key,
    required this.slices,
    this.legendLabelStyle,
    this.legendValueStyle,
    this.chartSize = 140,
    this.legendRowPadding = 3,
  });

  final List<PieSlice> slices;

  /// Legend category name style; defaults to the compact mobile `bodySmall`.
  final TextStyle? legendLabelStyle;

  /// Legend amount style; defaults to the compact mobile `labelSmall`.
  final TextStyle? legendValueStyle;

  /// Diameter of the donut chart in logical pixels.
  final double chartSize;

  /// Vertical padding of each legend row; defaults to the mobile spacing.
  final double legendRowPadding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = slices.fold<double>(0, (sum, slice) => sum + slice.value);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Spending by category',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          if (total <= 0)
            Text(
              'No expenses recorded this month.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final donut = SizedBox(
                  width: chartSize,
                  height: chartSize,
                  child: CustomPaint(
                    key: const ValueKey('home-category-pie'),
                    painter: _PiePainter(
                      slices: slices,
                      total: total,
                      // Match the fill `AppCard` resolves for this brightness,
                      // so the hole never cuts a different surface out of the
                      // card in dark mode.
                      holeColor: scheme.brightness == Brightness.dark
                          ? scheme.surfaceContainer
                          : scheme.surface,
                    ),
                  ),
                );
                final legend = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final slice in slices)
                      Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: legendRowPadding,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: slice.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                slice.label,
                                style: legendLabelStyle ??
                                    Theme.of(context).textTheme.bodySmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            // Keep a long label off its amount.
                            const SizedBox(width: 8),
                            CurrencyText(
                              amount: slice.value,
                              style: legendValueStyle ??
                                  Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                );

                // Too narrow for a donut beside its legend: stack them so
                // neither is squeezed below a readable width.
                if (constraints.maxWidth < _stackedLayoutBreakpoint) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: donut),
                      const SizedBox(height: 16),
                      legend,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    donut,
                    const SizedBox(width: 16),
                    Expanded(child: legend),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _PiePainter extends CustomPainter {
  _PiePainter({
    required this.slices,
    required this.total,
    required this.holeColor,
  });

  final List<PieSlice> slices;
  final double total;
  final Color holeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    var startAngle = -math.pi / 2;

    for (final slice in slices) {
      final sweep = (slice.value / total) * 2 * math.pi;
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        true,
        Paint()
          ..color = slice.color
          ..style = PaintingStyle.fill,
      );
      startAngle += sweep;
    }

    canvas.drawCircle(
      center,
      radius * 0.5,
      Paint()
        ..color = holeColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_PiePainter oldDelegate) {
    return oldDelegate.total != total ||
        oldDelegate.slices != slices ||
        oldDelegate.holeColor != holeColor;
  }
}
