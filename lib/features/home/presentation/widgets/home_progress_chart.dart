import 'dart:math' as math;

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

/// Line graph of cumulative spending: budget ceiling, current month, last month.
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

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Budget progress',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              DropdownButton<String?>(
                value: filter,
                underline: const SizedBox.shrink(),
                isDense: true,
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All categories'),
                  ),
                  for (final category in categories)
                    DropdownMenuItem<String?>(
                      value: category.id,
                      child: Text(category.name),
                    ),
                ],
                onChanged: (value) =>
                    ref.read(homeCategoryFilterProvider.notifier).state = value,
              ),
            ],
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
            data: (series) => SizedBox(
              height: 220,
              child: series.isEmpty
                  ? const Center(child: Text('No spending to chart yet'))
                  : CustomPaint(
                      key: const ValueKey('home-progress-chart'),
                      painter: _ProgressChartPainter(
                        series: series,
                        currencyCode: currencyCode,
                        ceilingColor: scheme.secondary,
                        goalColor: scheme.tertiary,
                        goalAmount: goalAmount,
                        currentColor: scheme.primary,
                        lastColor: scheme.outlineVariant,
                        gridColor: scheme.outline,
                        labelColor: scheme.onSurfaceVariant,
                        textDirection: Directionality.of(context),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _LegendDot(color: scheme.secondary, label: 'Budget ceiling'),
              _LegendDot(color: scheme.tertiary, label: 'Monthly goal'),
              _LegendDot(color: scheme.primary, label: 'This month'),
              _LegendDot(color: scheme.outlineVariant, label: 'Last month'),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressChartPainter extends CustomPainter {
  _ProgressChartPainter({
    required this.series,
    required this.currencyCode,
    required this.ceilingColor,
    required this.goalColor,
    required this.goalAmount,
    required this.currentColor,
    required this.lastColor,
    required this.gridColor,
    required this.labelColor,
    required this.textDirection,
  });

  final HomeProgressSeries series;
  final String currencyCode;
  final Color ceilingColor;
  final Color goalColor;
  final double goalAmount;
  final Color currentColor;
  final Color lastColor;
  final Color gridColor;
  final Color labelColor;
  final TextDirection textDirection;

  static const _leftPadding = 44.0;
  static const _rightPadding = 8.0;
  static const _topPadding = 10.0;
  static const _bottomPadding = 22.0;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(
      _leftPadding,
      _topPadding,
      size.width - _rightPadding,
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
        Offset(plot.left - 6, y),
        alignRight: true,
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

    _drawSeries(
      canvas,
      plot,
      series.lastCumulative,
      series.daysInCurrentMonth,
      lastColor,
    );
    _drawSeries(
      canvas,
      plot,
      series.currentCumulative,
      series.daysInCurrentMonth,
      currentColor,
      fill: currentColor.withValues(alpha: 0.08),
    );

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

  double _maxValue() {
    var maxValue = math.max(series.budgetLimit, goalAmount);
    for (final value in [
      ...series.currentCumulative,
      ...series.lastCumulative,
    ]) {
      if (value > maxValue) {
        maxValue = value;
      }
    }
    if (maxValue <= 0) {
      return 1;
    }
    return maxValue * 1.15;
  }

  double _yFor(double value, double maxValue, Rect plot) {
    return plot.bottom - (value / maxValue) * plot.height;
  }

  void _drawSeries(
    Canvas canvas,
    Rect plot,
    List<double> values,
    int totalDays,
    Color color, {
    Color? fill,
  }) {
    if (values.isEmpty) {
      return;
    }
    final denominator = math.max(totalDays - 1, 1);
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = plot.left + (i / denominator) * plot.width;
      final y = _yFor(values[i], _maxValue(), plot);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    if (fill != null) {
      final fillPath = Path.from(path)
        ..lineTo(
          plot.left + ((values.length - 1) / denominator) * plot.width,
          plot.bottom,
        )
        ..lineTo(plot.left, plot.bottom)
        ..close();
      canvas.drawPath(fillPath, Paint()..color = fill);
    }

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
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
  bool shouldRepaint(_ProgressChartPainter oldDelegate) {
    return oldDelegate.series != series ||
        oldDelegate.currencyCode != currencyCode ||
        oldDelegate.ceilingColor != ceilingColor ||
        oldDelegate.goalColor != goalColor ||
        oldDelegate.goalAmount != goalAmount ||
        oldDelegate.currentColor != currentColor ||
        oldDelegate.lastColor != lastColor;
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
