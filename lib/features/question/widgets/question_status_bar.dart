import 'package:flutter/material.dart';

import '../../game_shared/game_theme.dart';
import '../game_view_model.dart';

/// Score and streak pills with the countdown below them.
class QuestionStatusBar extends StatelessWidget {
  const QuestionStatusBar({required this.viewModel, super.key});

  final GameViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (viewModel.isPassAndPlay) ...<Widget>[
          Text(
            "${viewModel.playerName}'s turn",
            key: const ValueKey<String>('current-player'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          SizedBox(height: spacing.sm),
        ],
        Row(
          children: <Widget>[
            InfoPill(icon: Icons.star, text: 'Score ${viewModel.score}'),
            SizedBox(width: spacing.sm),
            InfoPill(
              icon: Icons.local_fire_department,
              text: 'Streak ${viewModel.streak}',
            ),
          ],
        ),
        SizedBox(height: spacing.md),
        CountdownBar(
          secondsLeft: viewModel.secondsLeft,
          totalSeconds: viewModel.totalSeconds,
        ),
      ],
    );
  }
}

class InfoPill extends StatelessWidget {
  const InfoPill({required this.icon, required this.text, super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: context.spacing.md),
      label: Text(text),
      visualDensity: VisualDensity.compact,
    );
  }
}

/// Seconds left and a bar that shrinks as the time runs out.
class CountdownBar extends StatelessWidget {
  const CountdownBar({
    required this.secondsLeft,
    required this.totalSeconds,
    super.key,
  });

  final int secondsLeft;
  final int totalSeconds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = context.spacing;
    final quiz = context.quizColors;
    final warning = secondsLeft <= GameViewModel.warningSeconds;
    final color = warning ? quiz.timerWarning : theme.colorScheme.primary;
    final track = warning
        ? quiz.timerWarningSurface
        : theme.colorScheme.surfaceContainerHighest;
    final fraction = totalSeconds <= 0 ? 0.0 : secondsLeft / totalSeconds;
    return Row(
      children: <Widget>[
        Icon(Icons.timer_outlined, color: color),
        SizedBox(width: spacing.sm),
        Text(
          '$secondsLeft s',
          style: theme.textTheme.titleMedium?.copyWith(color: color),
        ),
        SizedBox(width: spacing.md),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(context.radii.sm),
            child: LinearProgressIndicator(
              value: fraction.clamp(0.0, 1.0).toDouble(),
              minHeight: spacing.sm + spacing.xs,
              color: color,
              backgroundColor: track,
            ),
          ),
        ),
      ],
    );
  }
}
