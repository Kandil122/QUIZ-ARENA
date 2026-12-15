import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../domain/models/match.dart';

/// Bar chart of the player's accuracy per category (D-16). Owner: Member D.
///
/// The numbers come straight from C's `getAccuracyStats` (C-14): answered
/// questions per category, skipped ones left out. Under the chart, a list
/// gives every bar's exact value, which also serves screen readers.
class AccuracyChart extends StatelessWidget {
  const AccuracyChart({
    required this.stats,
    required this.categoryName,
    super.key,
  });

  final List<CategoryAccuracy> stats;

  /// Category name for an id, or null when it is unknown.
  final String? Function(int? categoryId) categoryName;

  /// The label of the bar for packs and "any category" games.
  static const String otherLabel = 'Mixed & packs';

  String _name(CategoryAccuracy stat) => stat.categoryId == null
      ? otherLabel
      : categoryName(stat.categoryId) ?? 'Category ${stat.categoryId}';

  /// "Entertainment: Video Games" → "Video Games", to fit under a bar.
  static String shortName(String name) {
    final colon = name.lastIndexOf(': ');
    return colon == -1 ? name : name.substring(colon + 2);
  }

  static int percent(CategoryAccuracy stat) => (stat.accuracy * 100).round();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
    );

    return DecoratedBox(
      key: const Key('profile-accuracy-chart'),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(radii.md),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Accuracy by category',
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onSurface,
              ),
            ),
            SizedBox(height: spacing.md),
            ExcludeSemantics(
              child: SizedBox(
                height: 200,
                child: BarChart(
                  BarChartData(
                    minY: 0,
                    maxY: 100,
                    alignment: BarChartAlignment.spaceAround,
                    borderData: FlBorderData(show: false),
                    gridData: FlGridData(
                      drawVerticalLine: false,
                      horizontalInterval: 25,
                      getDrawingHorizontalLine: (_) =>
                          FlLine(color: colors.outlineVariant, strokeWidth: 1),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 40,
                          interval: 25,
                          getTitlesWidget: (value, meta) => SideTitleWidget(
                            meta: meta,
                            child: Text('${value.round()}%', style: labelStyle),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 32,
                          getTitlesWidget: (value, meta) {
                            final index = value.toInt();
                            if (index < 0 || index >= stats.length) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              meta: meta,
                              child: SizedBox(
                                width: 64,
                                child: Text(
                                  shortName(_name(stats[index])),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: labelStyle,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => colors.inverseSurface,
                        getTooltipItem: (group, _, _, _) {
                          final stat = stats[group.x];
                          return BarTooltipItem(
                            '${_name(stat)}\n${percent(stat)}% '
                            '(${stat.correct} of ${stat.answered})',
                            theme.textTheme.labelMedium!.copyWith(
                              color: colors.onInverseSurface,
                            ),
                          );
                        },
                      ),
                    ),
                    barGroups: <BarChartGroupData>[
                      for (var i = 0; i < stats.length; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: <BarChartRodData>[
                            BarChartRodData(
                              toY: stats[i].accuracy * 100,
                              color: colors.primary,
                              width: 18,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(radii.sm),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: spacing.md),
            for (final stat in stats)
              Semantics(
                container: true,
                label:
                    '${_name(stat)}: ${percent(stat)} percent, '
                    '${stat.correct} of ${stat.answered} correct',
                excludeSemantics: true,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: spacing.xs / 2),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          _name(stat),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        '${percent(stat)}%  ·  ${stat.correct}/${stat.answered}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
