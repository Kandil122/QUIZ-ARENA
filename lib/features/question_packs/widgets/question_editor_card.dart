import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';
import '../pack_editor_view_model.dart';

/// Edits one question: its text, 4 options and which option is correct.
class QuestionEditorCard extends StatelessWidget {
  const QuestionEditorCard({
    required this.question,
    required this.number,
    required this.total,
    required this.showErrors,
    required this.onCorrectChanged,
    required this.onMove,
    required this.onRemove,
    super.key,
  });

  final QuestionDraft question;

  /// 1-based position, shown as "Question 3".
  final int number;
  final int total;
  final bool showErrors;
  final ValueChanged<int> onCorrectChanged;

  /// Called with -1 to move up and +1 to move down.
  final ValueChanged<int> onMove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();
    final radii = theme.extension<AppRadii>() ?? const AppRadii.light();

    return Card(
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.md),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: ListenableBuilder(
          listenable: question.listenable,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Question $number',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Move question $number up',
                    onPressed: number > 1 ? () => onMove(-1) : null,
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  IconButton(
                    tooltip: 'Move question $number down',
                    onPressed: number < total ? () => onMove(1) : null,
                    icon: const Icon(Icons.arrow_downward),
                  ),
                  IconButton(
                    tooltip: 'Remove question $number',
                    onPressed: onRemove,
                    color: colors.error,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
              SizedBox(height: spacing.sm),
              TextField(
                key: ValueKey<String>('question-text-${question.id}'),
                controller: question.text,
                maxLength: PackEditorLimits.questionLength,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Question',
                  border: const OutlineInputBorder(),
                  errorText: showErrors ? question.textError : null,
                ),
              ),
              SizedBox(height: spacing.sm),
              Text(
                'Answers: tap the circle next to the correct one',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              SizedBox(height: spacing.sm),
              for (var i = 0; i < QuestionDraft.optionCount; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: spacing.xs),
                  child: _OptionField(
                    question: question,
                    index: i,
                    showErrors: showErrors,
                    onMarkCorrect: () => onCorrectChanged(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionField extends StatelessWidget {
  const _OptionField({
    required this.question,
    required this.index,
    required this.showErrors,
    required this.onMarkCorrect,
  });

  final QuestionDraft question;
  final int index;
  final bool showErrors;
  final VoidCallback onMarkCorrect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quizColors = theme.extension<QuizColors>() ?? QuizColors.light;
    final isCorrect = question.correctIndex == index;
    final label = optionLabel(index);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: IconButton(
            key: ValueKey<String>('correct-${question.id}-$index'),
            tooltip: isCorrect
                ? 'Option $label is the correct answer'
                : 'Mark option $label as correct',
            isSelected: isCorrect,
            color: isCorrect ? quizColors.correct : null,
            onPressed: onMarkCorrect,
            icon: const Icon(Icons.radio_button_unchecked),
            selectedIcon: const Icon(Icons.check_circle),
          ),
        ),
        Expanded(
          child: TextField(
            key: ValueKey<String>('option-${question.id}-$index'),
            controller: question.options[index],
            maxLength: PackEditorLimits.optionLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Option $label',
              helperText: isCorrect ? 'Correct answer' : null,
              helperStyle: theme.textTheme.bodySmall?.copyWith(
                color: quizColors.correct,
              ),
              counterText: '',
              filled: isCorrect,
              fillColor: isCorrect ? quizColors.correctSurface : null,
              border: const OutlineInputBorder(),
              errorText: showErrors ? question.optionError(index) : null,
            ),
          ),
        ),
      ],
    );
  }
}
