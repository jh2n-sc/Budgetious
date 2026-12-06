import 'dart:math' as math;

import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/features/goals/presentation/providers.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../budgets/presentation/providers.dart';

import '../../domain/home_dashboard.dart';
import '../providers.dart';

/// Below this card width the category selector drops to its own row under the
/// `Budget progress` title.
const double _stackedHeaderBreakpoint = 320;

/// Line graph of cumulative spending for the budget month.
///
/// Draws the budget ceiling, the monthly goal, this month's spend up to today,
/// and — while the month is in progress — a dashed projection to month-end.
class HomeProgressChart extends ConsumerWidget {
  const HomeProgressChart({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(homeProgressProvider);
    final categories =
        ref.watch(categoryListProvider).valueOrNull ?? const <Category>[];
    final filter = ref.watch(homeCategoryFilterProvider);
    final month = ref.watch(homeSelectedMonthProvider);
    final goal = ref.watch(goalForMonthProvider(month)).valueOrNull;
    final goalAmount = filter == null ? (goal?.amount ?? 0) : 0.0;
    final currencyCode = ref.watch(
      settingsControllerProvider.select((settings) => settings.currencyCode),
    );
    final scheme = Theme.of(context).colorScheme;
    Color projectionColorFor(HomeProgressSeries series) => _projectionColor(
          series: series,
          scheme: scheme,
          goalAmount: goalAmount,
        );
    final dataSeries = progress.valueOrNull;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final title = Text(
                'Budget progress',
                style: Theme.of(context).textTheme.titleMedium,
              );
              final selector = _CategorySelector(
                categories: categories,
                selected: filter,
                onChanged: (value) =>
                    ref.read(homeCategoryFilterProvider.notifier).state = value,
              );

              // A long category name plus a large text scale can leave the
              // selector no room beside the title; stack it instead of
              // squeezing both.
              if (constraints.maxWidth < _stackedHeaderBreakpoint) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title,
                    const SizedBox(height: 8),
                    selector,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: 8),
                  Flexible(child: selector),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          progress.when(
            loading: () => const SizedBox(
              height: 220,
              child: AppLoadingIndicator(),
            ),
            error: (_, __) => const SizedBox(
              height: 220,
              child: Center(child: Text('Could not load progress')),
            ),
            data: (series) {
              final projectionColor = projectionColorFor(series);
              final status = _ProjectionStatus(
                series: series,
                projectionColor: projectionColor,
                scheme: scheme,
                goalAmount: goalAmount,
                currencyCode: currencyCode,
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (status.isVisible) ...[
                    status,
                    const SizedBox(height: 12),
                  ],
                  SizedBox(
                    height: 220,
                    child: series.isEmpty
                        ? const Center(child: Text('No spending to chart yet'))
                        : CustomPaint(
                            key: const ValueKey('home-progress-chart'),
                            painter: ProgressChartPainter(
                              series: series,
                              currencyCode: currencyCode,
                              ceilingColor: AppTheme.ceilingAccent(scheme),
                              goalColor: AppTheme.goalAccent(scheme),
                              goalAmount: goalAmount,
                              currentColor: scheme.primary,
                              projectionColor: projectionColor,
                              gridColor: scheme.outline,
                              labelColor: scheme.onSurfaceVariant,
                              surfaceColor: scheme.surface,
                              textDirection: Directionality.of(context),
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _LegendItem(
                color: AppTheme.ceilingAccent(scheme),
                label: 'Budget ceiling',
              ),
              _LegendItem(
                  color: AppTheme.goalAccent(scheme), label: 'Monthly goal'),
              _LegendItem(color: scheme.primary, label: 'This month'),
              if (dataSeries != null && dataSeries.hasProjection)
                _LegendItem(
                  color: projectionColorFor(dataSeries),
                  label: 'Projected',
                  dashed: true,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Semantic colour for the projection: over the ceiling, over the goal, or
/// on track.
Color _projectionColor({
  required HomeProgressSeries series,
  required ColorScheme scheme,
  required double goalAmount,
}) {
  final projectedTotal = series.projectedTotal;
  if (projectedTotal == null) {
    return scheme.primary;
  }
  if (series.budgetLimit > 0 && projectedTotal > series.budgetLimit) {
    return scheme.error;
  }
  if (goalAmount > 0 && projectedTotal > goalAmount) {
    return AppTheme.goalAccent(scheme);
  }
  return scheme.primary;
}

/// Compact projection headline shown above the chart, or the "gathering pace"
/// caption on the first days of the month.
class _ProjectionStatus extends StatelessWidget {
  const _ProjectionStatus({
    required this.series,
    required this.projectionColor,
    required this.scheme,
    required this.goalAmount,
    required this.currencyCode,
  });

  final HomeProgressSeries series;
  final Color projectionColor;
  final ColorScheme scheme;
  final double goalAmount;
  final String currencyCode;

  bool get _hasProjection => series.hasProjection;

  /// A month that already holds spend but has too few elapsed days to project.
  bool get _isGatheringPace =>
      !_hasProjection &&
      series.isCurrentMonth &&
      series.elapsedDays < HomeProgressSeries.minProjectionDays &&
      series.currentCumulative.isNotEmpty &&
      series.currentCumulative[series.elapsedDays - 1] > 0;

  bool get isVisible => _hasProjection || _isGatheringPace;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_hasProjection) {
      final projectedTotal = series.projectedTotal!;
      final overLimit =
          (series.budgetLimit > 0 && projectedTotal > series.budgetLimit) ||
              (goalAmount > 0 && projectedTotal > goalAmount);
      final label = 'Projected ${_formatAmount(projectedTotal, currencyCode)}'
          ' · ${_formatAmount(series.dailyPace, currencyCode)}/day';

      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          key: const ValueKey('home-progress-projection-pill'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: projectionColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                overLimit ? Icons.trending_up : Icons.auto_graph,
                size: 15,
                color: projectionColor,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: projectionColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Text(
      'Projection available from day ${HomeProgressSeries.minProjectionDays}',
      key: const ValueKey('home-progress-gathering-pace'),
      style: theme.textTheme.labelSmall?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    );
  }
}

/// Precise for typical monthly amounts, compact for very large ones.
String _formatAmount(double value, String currencyCode) {
  final symbol = currencySymbol(currencyCode);
  if (value >= 100000) {
    return NumberFormat.compactCurrency(
      locale: 'en_US',
      symbol: symbol,
      decimalDigits: 1,
    ).format(value);
  }
  return NumberFormat.currency(
    locale: 'en_US',
    symbol: symbol,
    decimalDigits: 0,
  ).format(value);
}

class ProgressChartPainter extends CustomPainter {
  ProgressChartPainter({
    required this.series,
    required this.currencyCode,
    required this.ceilingColor,
    required this.goalColor,
    required this.goalAmount,
    required this.currentColor,
    required this.projectionColor,
    required this.gridColor,
    required this.labelColor,
    required this.surfaceColor,
    required this.textDirection,
  });

  final HomeProgressSeries series;
  final String currencyCode;
  final Color ceilingColor;
  final Color goalColor;
  final double goalAmount;
  final Color currentColor;
  final Color projectionColor;
  final Color gridColor;
  final Color labelColor;
  final Color surfaceColor;
  final TextDirection textDirection;

  static const _leftPadding = 44.0;
  static const _rightPadding = 8.0;
  static const _topPadding = 10.0;
  static const _bottomPadding = 22.0;

  /// Fraction of the plot height at which the budget ceiling (or the monthly
  /// goal) line sits, leaving a clear 10% headroom band above it for the
  /// projection to cross the ceiling.
  static const double ceilingFigureFraction = 0.90;

  /// Y-axis upper bound for [series].
  ///
  /// The ceiling is anchored at [ceilingFigureFraction] of the plot height, so
  /// `budgetLimit / maxValue == 0.90`. A projection that overshoots the ceiling
  /// therefore crosses the ceiling line just below the top edge and clips
  /// cleanly inside the plot instead of flattening the ceiling towards the
  /// middle of the chart.
  ///
  /// The baseline is `max(budgetLimit, goalAmount)`, raised to the actual spend
  /// to date when the month has already overspent, so real over-budget spending
  /// never clips off the chart. `projectedTotal` deliberately does *not* inflate
  /// the axis: the dashed projection is clipped to the plot and its exact value
  /// is already shown by the projection pill above the chart.
  @visibleForTesting
  static double computeMaxValue({
    required HomeProgressSeries series,
    required double goalAmount,
  }) {
    var baselineMax = math.max(series.budgetLimit, goalAmount);
    final elapsed =
        series.elapsedDays.clamp(0, series.currentCumulative.length);
    for (var i = 0; i < elapsed; i++) {
      final value = series.currentCumulative[i];
      if (value > baselineMax) {
        baselineMax = value;
      }
    }

    // Nothing to scale against (no ceiling, no goal, no spend yet): size the
    // axis from the projection alone, or fall back to a harmless unit range.
    if (baselineMax <= 0) {
      final projectedTotal = series.projectedTotal;
      if (projectedTotal != null && projectedTotal > 0) {
        return projectedTotal / ceilingFigureFraction;
      }
      return 1.0;
    }

    return baselineMax / ceilingFigureFraction;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Mirror the value-axis gutter: in RTL the labels sit on the right.
    final isRtl = textDirection == TextDirection.rtl;
    final leftPad = isRtl ? _rightPadding : _leftPadding;
    final rightPad = isRtl ? _leftPadding : _rightPadding;
    final plot = Rect.fromLTRB(
      leftPad,
      _topPadding,
      size.width - rightPad,
      size.height - _bottomPadding,
    );
    if (plot.width <= 0 || plot.height <= 0) {
      return;
    }

    final maxValue = _maxValue();
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.6)
      ..strokeWidth = 1;

    for (var i = 0; i <= 4; i++) {
      final fraction = i / 4;
      final y = plot.bottom - plot.height * fraction;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      _drawText(
        canvas,
        NumberFormat.compactCurrency(
          locale: 'en_US',
          symbol: currencySymbol(currencyCode),
          decimalDigits: 0,
        ).format(maxValue * fraction),
        Offset(isRtl ? plot.right + 6 : plot.left - 6, y),
        alignRight: !isRtl,
      );
    }

    if (series.budgetLimit > 0) {
      _drawSolidLine(
        canvas,
        plot,
        _yFor(series.budgetLimit, maxValue, plot),
        ceilingColor,
      );
    }

    if (goalAmount > 0) {
      _drawDashedLine(
        canvas,
        plot,
        _yFor(goalAmount, maxValue, plot),
        goalColor,
      );
    }

    // Actual spend stops at today: no flat "future" tail.
    final drawCount =
        series.elapsedDays.clamp(0, series.currentCumulative.length);

    if (drawCount > 0) {
      _drawSeries(
        canvas,
        plot,
        series.currentCumulative.sublist(0, drawCount),
        maxValue,
        currentColor,
        fill: currentColor.withValues(alpha: 0.08),
      );
    }

    if (series.hasProjection) {
      // Clamp the projection inside the plot so a very steep pace can never
      // paint over the axis labels or outside the card.
      canvas.save();
      canvas.clipRect(plot);
      _drawProjection(canvas, plot, maxValue);
      canvas.restore();
    }

    // Draw the Today anchor dot on top of both the actual curve and the
    // projected continuation so the junction reads crisply.
    if (drawCount > 0 && series.isCurrentMonth) {
      _drawTodayDot(
        canvas,
        plot,
        drawCount - 1,
        series.currentCumulative[drawCount - 1],
        maxValue,
      );
    }

    _drawText(canvas, '1', Offset(plot.left, plot.bottom + 4));
    final midDay = (series.daysInCurrentMonth / 2).round();
    _drawText(
      canvas,
      '$midDay',
      Offset(plot.left + plot.width / 2, plot.bottom + 4),
      centered: true,
    );
    _drawText(
      canvas,
      '${series.daysInCurrentMonth}',
      Offset(plot.right, plot.bottom + 4),
      alignRight: true,
    );
  }

  /// Y-axis upper bound, protected against a runaway projection spike.
  double _maxValue() {
    return computeMaxValue(series: series, goalAmount: goalAmount);
  }

  double _yFor(double value, double maxValue, Rect plot) {
    return plot.bottom - (value / maxValue) * plot.height;
  }

  Offset _pointFor(int dayIndex, double value, double maxValue, Rect plot) {
    final denominator = math.max(series.daysInCurrentMonth - 1, 1);
    final x = plot.left + (dayIndex / denominator) * plot.width;
    return Offset(x, _yFor(value, maxValue, plot));
  }

  void _drawSeries(
    Canvas canvas,
    Rect plot,
    List<double> values,
    double maxValue,
    Color color, {
    Color? fill,
  }) {
    if (values.isEmpty) {
      return;
    }
    final points = <Offset>[
      for (var i = 0; i < values.length; i++)
        _pointFor(i, values[i], maxValue, plot),
    ];

    if (fill != null) {
      final fillPath = Path()..moveTo(points.first.dx, plot.bottom);
      for (final point in points) {
        fillPath.lineTo(point.dx, point.dy);
      }
      fillPath
        ..lineTo(points.last.dx, plot.bottom)
        ..close();
      canvas.drawPath(fillPath, Paint()..color = fill);
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(path, _strokePaint(color));
  }

  void _drawProjection(Canvas canvas, Rect plot, double maxValue) {
    if (series.projectedCumulative.isEmpty) {
      return;
    }

    final startDay = series.elapsedDays - 1;
    final points = <Offset>[];
    for (var i = 0; i < series.projectedCumulative.length; i++) {
      final dayIndex = startDay + i;
      if (dayIndex < 0) {
        continue;
      }
      points.add(
          _pointFor(dayIndex, series.projectedCumulative[i], maxValue, plot));
    }
    if (points.isEmpty) {
      return;
    }

    if (points.length > 1) {
      final fillPath = Path()..moveTo(points.first.dx, plot.bottom);
      for (final point in points) {
        fillPath.lineTo(point.dx, point.dy);
      }
      fillPath
        ..lineTo(points.last.dx, plot.bottom)
        ..close();
      canvas.drawPath(
        fillPath,
        Paint()..color = projectionColor.withValues(alpha: 0.06),
      );
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    _drawDashedPath(canvas, path, _strokePaint(projectionColor));
  }

  void _drawTodayDot(
    Canvas canvas,
    Rect plot,
    int dayIndex,
    double value,
    double maxValue,
  ) {
    final center = _pointFor(dayIndex, value, maxValue, plot);
    canvas.drawCircle(center, 4.5, Paint()..color = surfaceColor);
    canvas.drawCircle(center, 3.5, Paint()..color = currentColor);
  }

  Paint _strokePaint(Color color) {
    return Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    const dash = 6.0;
    const gap = 5.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  void _drawDashedLine(Canvas canvas, Rect plot, double y, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    const dash = 6.0;
    const gap = 5.0;
    var x = plot.left;
    while (x < plot.right) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dash, plot.right), y),
        paint,
      );
      x += dash + gap;
    }
  }

  void _drawSolidLine(Canvas canvas, Rect plot, double y, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), paint);
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset, {
    bool alignRight = false,
    bool centered = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 10, color: labelColor),
      ),
      textDirection: textDirection,
    )..layout();

    var dx = offset.dx;
    if (alignRight) {
      dx -= painter.width;
    } else if (centered) {
      dx -= painter.width / 2;
    }
    painter.paint(canvas, Offset(dx, offset.dy));
  }

  @override
  bool shouldRepaint(ProgressChartPainter oldDelegate) {
    return oldDelegate.series != series ||
        oldDelegate.currencyCode != currencyCode ||
        oldDelegate.ceilingColor != ceilingColor ||
        oldDelegate.goalColor != goalColor ||
        oldDelegate.goalAmount != goalAmount ||
        oldDelegate.currentColor != currentColor ||
        oldDelegate.projectionColor != projectionColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.labelColor != labelColor ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.textDirection != textDirection;
  }
}

/// Category filter control: a bordered, tinted pill so it reads as an
/// interactive control next to the static `Budget progress` title.
///
/// The selected label ellipsizes inside a bounded width, so a long category
/// name can never overflow the card.
class _CategorySelector extends StatelessWidget {
  const _CategorySelector({
    required this.categories,
    required this.selected,
    required this.onChanged,
  });

  final List<Category> categories;
  final String? selected;
  final ValueChanged<String?> onChanged;

  /// Upper bound for the control so it never crowds out the title.
  static const double _maxWidth = 220;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: DropdownButton<String?>(
            value: selected,
            underline: const SizedBox.shrink(),
            isDense: true,
            isExpanded: true,
            borderRadius: BorderRadius.circular(8),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text(
                  'All categories',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              for (final category in categories)
                DropdownMenuItem<String?>(
                  value: category.id,
                  child: Text(
                    category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  final Color color;
  final String label;

  /// Renders two short dashes instead of a dot, matching the dashed
  /// projection curve in the chart.
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dashed)
          SizedBox(
            width: 14,
            height: 10,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _dash(),
                const SizedBox(width: 2),
                _dash(),
              ],
            ),
          )
        else
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        const SizedBox(width: 6),
        // Flexible so a large text scale wraps the label instead of
        // overflowing its legend slot.
        Flexible(
          child: Text(label, style: Theme.of(context).textTheme.labelSmall),
        ),
      ],
    );
  }

  Widget _dash() {
    return Container(
      width: 5,
      height: 2,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}
