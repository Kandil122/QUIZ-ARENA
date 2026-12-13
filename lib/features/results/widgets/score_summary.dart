import 'package:flutter/material.dart';

import '../../game_shared/game_theme.dart';
import '../results_view_model.dart';

/// The big score of the chosen player, with who won in pass-and-play.
class ScoreSummary extends StatelessWidget {
  const ScoreSummary({required this.summary, this.headline, super.key});

  final PlayerSummary summary;

  /// "Sara wins!" or the tie line. Shown only in pass-and-play.
  final String? headline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = context.spacing;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          children: <Widget>[
            if (headline != null) ...<Widget>[
              Text(
                headline!,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              SizedBox(height: spacing.sm),
            ],
            Text(summary.nickname, style: theme.textTheme.titleMedium),
            SizedBox(height: spacing.sm),
            Text(
              '${summary.points}',
              style: theme.textTheme.displayMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            Text('points', style: theme.textTheme.labelLarge),
            SizedBox(height: spacing.sm),
            Text(
              '${summary.correct} of ${summary.total} correct',
              style: theme.textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

/// Correct, wrong, skipped and average time, side by side.
class BreakdownRow extends StatelessWidget {
  const BreakdownRow({required this.summary, super.key});

  final PlayerSummary summary;

  @override
  Widget build(BuildContext context) {
    final quiz = context.quizColors;
    final scheme = Theme.of(context).colorScheme;
    final spacing = context.spacing;
    return Row(
      children: <Widget>[
        Expanded(
          child: _Stat(
            label: 'Correct',
            value: '${summary.correct}',
            color: quiz.correct,
          ),
        ),
        SizedBox(width: spacing.sm),
        Expanded(
          child: _Stat(
            label: 'Wrong',
            value: '${summary.wrong}',
            color: quiz.wrong,
          ),
        ),
        SizedBox(width: spacing.sm),
        Expanded(
          child: _Stat(
            label: 'Skipped',
            value: '${summary.skipped}',
            color: scheme.onSurfaceVariant,
          ),
        ),
        SizedBox(width: spacing.sm),
        Expanded(
          child: _Stat(
            label: 'Avg time',
            value: '${summary.averageSeconds.toStringAsFixed(1)} s',
            color: scheme.primary,
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = context.spacing;
    return Card(
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: spacing.md,
          horizontal: spacing.sm,
        ),
        child: Column(
          children: <Widget>[
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(color: color),
            ),
            SizedBox(height: spacing.xs),
            Text(
              label,
              style: theme.textTheme.labelMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
