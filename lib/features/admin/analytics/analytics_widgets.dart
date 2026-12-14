import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/features/admin/analytics/admin_analytics.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "vs previous 30 days" under each KPI.
String comparedWith(AnalyticsPeriod p) => switch (p) {
      AnalyticsPeriod.week => tr('vs previous 7 days'),
      AnalyticsPeriod.month => tr('vs previous 30 days'),
      AnalyticsPeriod.year => tr('vs previous 12 months'),
    };

/// Revenue over the period as a smooth line with a soft fill; touch a
/// point to see that day's (or month's) revenue and orders.
class SalesChart extends StatelessWidget {
  final AdminAnalytics data;

  /// No grid or value axis, a lighter fill and only a few date labels.
  final bool compact;

  const SalesChart({super.key, required this.data, this.compact = false});

  String _bucketLabel(DateTime d, {bool long = false}) {
    if (data.period == AnalyticsPeriod.year) {
      return long ? '${_months[d.month - 1]} ${d.year}' : _months[d.month - 1];
    }
    return '${d.day} ${_months[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final points = data.series;
    if (points.isEmpty || points.every((p) => p.revenue == 0)) {
      return SizedBox(
        height: 160,
        child: Center(
          // Revenue only counts paid orders, so orders can exist with no
          // revenue yet (cash on delivery not collected): say which.
          child: Text(
              data.orders.value > 0
                  ? tr(
                      'No paid orders yet. Cash on delivery counts once collected.')
                  : tr('No sales in this period yet.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted)),
        ),
      );
    }
    final peak = points.map((p) => p.revenue).reduce(math.max);
    final step = _niceStep(peak / 3);
    final maxY = step * (peak / step).ceil();
    final labelEvery = switch (data.period) {
      AnalyticsPeriod.week => compact ? 3 : 2,
      AnalyticsPeriod.month => compact ? 10 : 7,
      AnalyticsPeriod.year => compact ? 4 : 2,
    };
    final line = AppColors.accent;

    return SizedBox(
      height: compact ? 150 : 190,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: maxY,
          minX: 0,
          maxX: (points.length - 1).toDouble(),
          gridData: FlGridData(
            show: !compact,
            drawVerticalLine: false,
            horizontalInterval: step,
            getDrawingHorizontalLine: (_) => FlLine(
                color: AppColors.border, strokeWidth: 1, dashArray: [4, 4]),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: !compact,
                reservedSize: 38,
                interval: step,
                getTitlesWidget: (value, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(formatCompact(value),
                      style: TextStyle(
                          fontSize: AppText.micro, color: AppColors.muted)),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final i = value.toInt();
                  final fromEnd = points.length - 1 - i;
                  if (i < 0 ||
                      i >= points.length ||
                      value != i.toDouble() ||
                      fromEnd % labelEvery != 0) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: meta,
                    fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                    child: Text(_bucketLabel(points[i].start),
                        style: TextStyle(
                            fontSize: AppText.micro, color: AppColors.muted)),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.text,
              tooltipBorderRadius: BorderRadius.circular(AppRadius.sm),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    '${_bucketLabel(points[s.x.toInt()].start, long: true)}\n',
                    TextStyle(
                        color: AppColors.background.withValues(alpha: 0.75),
                        fontSize: AppText.caption),
                    children: [
                      TextSpan(
                        text: formatRs(points[s.x.toInt()].revenue),
                        style: TextStyle(
                            color: AppColors.background,
                            fontWeight: FontWeight.w700,
                            fontSize: AppText.bodySmall),
                      ),
                      TextSpan(
                        text: '  •  ${tr('{0} orders', [
                              points[s.x.toInt()].orders
                            ])}',
                        style: TextStyle(
                            color: AppColors.background.withValues(alpha: 0.75),
                            fontSize: AppText.caption),
                      ),
                    ],
                  ),
              ],
            ),
            getTouchedSpotIndicator: (bar, indexes) => [
              for (final _ in indexes)
                TouchedSpotIndicatorData(
                  FlLine(
                      color: line.withValues(alpha: 0.4),
                      strokeWidth: 1.5,
                      dashArray: [3, 3]),
                  FlDotData(
                    getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                        radius: 5,
                        color: AppColors.surface,
                        strokeWidth: 3,
                        strokeColor: line),
                  ),
                ),
            ],
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < points.length; i++)
                  FlSpot(i.toDouble(), points[i].revenue),
              ],
              isCurved: true,
              curveSmoothness: 0.25,
              preventCurveOverShooting: true,
              color: line,
              barWidth: compact ? 2.2 : 2.6,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    line.withValues(alpha: compact ? 0.12 : 0.28),
                    line.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(milliseconds: 350),
      ),
    );
  }

  /// 1, 2, 2.5 or 5 × a power of ten, at least [raw].
  static double _niceStep(double raw) {
    if (raw <= 0) return 1;
    final exp = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    for (final m in [1.0, 2.0, 2.5, 5.0, 10.0]) {
      if (m * exp >= raw) return m * exp;
    }
    return 10 * exp;
  }
}
