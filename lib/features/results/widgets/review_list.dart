import 'package:flutter/material.dart';

import '../../../domain/models/match_answer.dart';
import '../../game_shared/game_theme.dart';

/// Every question with what was chosen, the right answer and the time.
class ReviewList extends StatelessWidget {
  const ReviewList({required this.answers, super.key});

  final List<MatchAnswer> answers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = context.spacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Review', style: theme.textTheme.titleMedium),
        SizedBox(height: spacing.sm),
        for (var i = 0; i < answers.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: spacing.sm),
            child: ReviewTile(number: i + 1, answer: answers[i]),
          ),
      ],
    );
  }
}

class ReviewTile extends StatelessWidget {
  const ReviewTile({required this.number, required this.answer, super.key});

  final int number;
  final MatchAnswer answer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiz = context.quizColors;
    final spacing = context.spacing;
    final skipped = answer.skipped || answer.chosenIndex == null;

    final IconData icon;
    final Color color;
    final Color surface;
    if (skipped) {
      icon = Icons.remove_circle_outline;
      color = theme.colorScheme.onSurfaceVariant;
      surface = theme.colorScheme.surfaceContainerHighest;
    } else if (answer.isCorrect) {
      icon = Icons.check_circle;
      color = quiz.correct;
      surface = quiz.correctSurface;
    } else {
      icon = Icons.cancel;
      color = quiz.wrong;
      surface = quiz.wrongSurface;
    }

    final seconds = (answer.timeTakenMs / 1000).toStringAsFixed(1);
    return Card(
      color: surface,
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, color: color),
            SizedBox(width: spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '$number. ${answer.questionText}',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    skipped
                        ? 'Skipped'
                        : 'Your answer: ${answer.chosenAnswer}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  if (skipped || !answer.isCorrect)
                    Text(
                      'Correct answer: ${answer.correctAnswer}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  SizedBox(height: spacing.xs),
                  Text(
                    '$seconds s  |  ${answer.points} pts',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
