import 'package:flutter/material.dart';

import '../../../domain/models/question.dart';
import '../../game_shared/game_theme.dart';

/// The question text with its difficulty.
class QuestionCard extends StatelessWidget {
  const QuestionCard({required this.question, super.key});

  final Question question;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = context.spacing;
    final difficulty = question.difficulty;
    final label = difficulty.isEmpty
        ? ''
        : '${difficulty[0].toUpperCase()}${difficulty.substring(1)}';
    return Card(
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            SizedBox(height: spacing.sm),
            Text(
              question.text,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
