import 'package:flutter/material.dart';

import '../../game_shared/game_theme.dart';
import '../question_view_model.dart';

/// One answer option: a letter, the text, and a mark after the answer.
class AnswerOptionTile extends StatelessWidget {
  const AnswerOptionTile({
    required this.letter,
    required this.text,
    required this.status,
    required this.onTap,
    super.key,
  });

  final String letter;
  final String text;
  final OptionStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final quiz = context.quizColors;
    final spacing = context.spacing;
    final shape = BorderRadius.circular(context.radii.md);

    final Color background;
    final Color border;
    final Widget? mark;
    switch (status) {
      case OptionStatus.correct:
        background = quiz.correctSurface;
        border = quiz.correct;
        mark = Icon(Icons.check_circle, color: quiz.correct);
      case OptionStatus.wrong:
        background = quiz.wrongSurface;
        border = quiz.wrong;
        mark = Icon(Icons.cancel, color: quiz.wrong);
      case OptionStatus.idle:
      case OptionStatus.dimmed:
      case OptionStatus.removed:
        background = scheme.surface;
        border = scheme.outlineVariant;
        mark = null;
    }
    final textColor = status == OptionStatus.dimmed
        ? scheme.onSurface.withValues(alpha: 0.6)
        : scheme.onSurface;

    final tile = Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: shape,
        side: BorderSide(color: border, width: 1.5),
      ),
      child: InkWell(
        onTap: status == OptionStatus.idle ? onTap : null,
        borderRadius: shape,
        child: Padding(
          padding: EdgeInsets.all(spacing.md),
          child: Row(
            children: <Widget>[
              CircleAvatar(
                radius: spacing.md,
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.onPrimaryContainer,
                child: Text(letter, style: theme.textTheme.labelLarge),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: Text(
                  text,
                  style: theme.textTheme.bodyLarge?.copyWith(color: textColor),
                ),
              ),
              if (mark != null) ...<Widget>[SizedBox(width: spacing.sm), mark],
            ],
          ),
        ),
      ),
    );
    return status == OptionStatus.removed
        ? Opacity(opacity: 0.4, child: IgnorePointer(child: tile))
        : tile;
  }
}
