import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/errors/app_exception.dart';
import '../../core/responsive/breakpoints.dart';
import '../../core/theme/theme_extensions.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../core/widgets/error_state_widget.dart';
import '../../core/widgets/loading_state_widget.dart';
import '../../domain/models/question_pack.dart';
import 'pack_editor_view_model.dart';
import 'widgets/question_editor_card.dart';

/// Width of the pack details and question list in the wide layout.
const double _wideSideWidth = 360;

/// Creates or edits a question pack. Owner: Member C (C-04).
///
/// Phone: one scrolling page with the pack details and every question.
/// Wide (tablet or landscape): pack details and the question list on the
/// left, the selected question on the right.
///
/// All text lives in the [PackEditorViewModel] above this screen, so
/// rotating or resizing never loses what was typed.
class PackEditorScreen extends StatelessWidget {
  const PackEditorScreen({required this.onSaved, super.key});

  /// Called after the pack was saved, usually to go back.
  final ValueChanged<QuestionPack> onSaved;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PackEditorViewModel>();
    final ready = viewModel.status == PackEditorStatus.ready;

    return PopScope<Object?>(
      canPop: !viewModel.hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_confirmDiscard(context));
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(viewModel.isNew ? 'New pack' : 'Edit pack'),
          actions: <Widget>[
            if (ready)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilledButton.icon(
                  onPressed: viewModel.isSaving
                      ? null
                      : () => unawaited(_save(context, viewModel)),
                  icon: viewModel.isSaving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: const Text('Save'),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: switch (viewModel.status) {
            PackEditorStatus.loading => const LoadingStateWidget(
              message: 'Loading pack...',
            ),
            PackEditorStatus.error => ErrorStateWidget(
              message: viewModel.errorMessage ?? 'Could not load the pack.',
              onRetry: () => unawaited(viewModel.load()),
            ),
            PackEditorStatus.notFound => const EmptyStateWidget(
              message:
                  'This pack cannot be edited. It was deleted or imported '
                  'from a friend.',
            ),
            PackEditorStatus.ready =>
              isWideLayout(context)
                  ? _WideEditor(viewModel: viewModel)
                  : _PhoneEditor(viewModel: viewModel),
          },
        ),
      ),
    );
  }

  Future<void> _save(
    BuildContext context,
    PackEditorViewModel viewModel,
  ) async {
    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final saved = await viewModel.save();
      if (saved == null) {
        messenger?.showSnackBar(
          const SnackBar(content: Text('Fix the highlighted fields first.')),
        );
        return;
      }
      messenger?.showSnackBar(
        SnackBar(content: Text('Saved "${saved.title}"')),
      );
      onSaved(saved);
    } on AppException catch (error) {
      messenger?.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _confirmDiscard(BuildContext context) async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('What you changed in this pack will be lost.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if ((discard ?? false) && context.mounted) Navigator.of(context).pop();
  }
}

class _PhoneEditor extends StatelessWidget {
  const _PhoneEditor({required this.viewModel});

  final PackEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final spacing =
        Theme.of(context).extension<AppSpacing>() ?? const AppSpacing.light();
    final questions = viewModel.questions;

    return ListView(
      key: const PageStorageKey<String>('pack-editor-phone'),
      padding: EdgeInsets.fromLTRB(
        spacing.md,
        spacing.md,
        spacing.md,
        spacing.xl * 2,
      ),
      children: <Widget>[
        _PackDetailsFields(viewModel: viewModel),
        SizedBox(height: spacing.lg),
        _QuestionsHeader(viewModel: viewModel),
        SizedBox(height: spacing.sm),
        for (var i = 0; i < questions.length; i++)
          Padding(
            key: ValueKey<String>('question-card-${questions[i].id}'),
            padding: EdgeInsets.only(bottom: spacing.md),
            child: _questionCard(viewModel, i),
          ),
        _AddQuestionButton(viewModel: viewModel),
      ],
    );
  }
}

class _WideEditor extends StatelessWidget {
  const _WideEditor({required this.viewModel});

  final PackEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final spacing =
        Theme.of(context).extension<AppSpacing>() ?? const AppSpacing.light();
    final selected = viewModel.selectedQuestion;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          width: _wideSideWidth,
          child: ListView(
            key: const PageStorageKey<String>('pack-editor-side'),
            padding: EdgeInsets.all(spacing.md),
            children: <Widget>[
              _PackDetailsFields(viewModel: viewModel),
              SizedBox(height: spacing.lg),
              _QuestionsHeader(viewModel: viewModel),
              SizedBox(height: spacing.sm),
              for (var i = 0; i < viewModel.questions.length; i++)
                _QuestionNavTile(viewModel: viewModel, index: i),
              SizedBox(height: spacing.sm),
              _AddQuestionButton(viewModel: viewModel),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: selected == null
              ? const EmptyStateWidget(
                  message: 'No questions yet. Tap "Add question" to start.',
                )
              : ListView(
                  key: const PageStorageKey<String>('pack-editor-question'),
                  padding: EdgeInsets.all(spacing.lg),
                  children: <Widget>[
                    KeyedSubtree(
                      key: ValueKey<String>('question-card-${selected.id}'),
                      child: _questionCard(viewModel, viewModel.selectedIndex),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

Widget _questionCard(PackEditorViewModel viewModel, int index) {
  final question = viewModel.questions[index];
  return QuestionEditorCard(
    question: question,
    number: index + 1,
    total: viewModel.questions.length,
    showErrors: viewModel.showErrors,
    onCorrectChanged: (option) => viewModel.setCorrectIndex(question, option),
    onMove: (offset) => viewModel.moveQuestion(index, offset),
    onRemove: () => viewModel.removeQuestion(index),
  );
}

class _PackDetailsFields extends StatelessWidget {
  const _PackDetailsFields({required this.viewModel});

  final PackEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final spacing =
        Theme.of(context).extension<AppSpacing>() ?? const AppSpacing.light();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          key: const ValueKey<String>('pack-title'),
          controller: viewModel.title,
          maxLength: PackEditorLimits.titleLength,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'Pack title',
            border: const OutlineInputBorder(),
            errorText: viewModel.showErrors ? viewModel.titleError : null,
          ),
        ),
        SizedBox(height: spacing.sm),
        TextField(
          key: const ValueKey<String>('pack-description'),
          controller: viewModel.description,
          maxLength: PackEditorLimits.descriptionLength,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Description (optional)',
            border: const OutlineInputBorder(),
            errorText: viewModel.showErrors ? viewModel.descriptionError : null,
          ),
        ),
      ],
    );
  }
}

class _QuestionsHeader extends StatelessWidget {
  const _QuestionsHeader({required this.viewModel});

  final PackEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final count = viewModel.questions.length;
    final missing = QuestionPack.minQuestionsToPlay - count;
    final error = viewModel.showErrors ? viewModel.questionsError : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Questions ($count)', style: theme.textTheme.titleMedium),
        if (error != null)
          Text(
            error,
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
          )
        else if (missing > 0)
          Text(
            'Add $missing more to play this pack '
            '(${QuestionPack.minQuestionsToPlay} needed).',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

class _QuestionNavTile extends StatelessWidget {
  const _QuestionNavTile({required this.viewModel, required this.index});

  final PackEditorViewModel viewModel;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radii = theme.extension<AppRadii>() ?? const AppRadii.light();
    final question = viewModel.questions[index];
    final selected = index == viewModel.selectedIndex;

    return ListenableBuilder(
      listenable: question.listenable,
      builder: (context, _) {
        final text = question.text.text.trim();
        final invalid = viewModel.showErrors && question.hasErrors;
        return ListTile(
          selected: selected,
          selectedTileColor: colors.secondaryContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radii.md),
          ),
          onTap: () => viewModel.select(index),
          leading: CircleAvatar(radius: 16, child: Text('${index + 1}')),
          title: Text(
            text.isEmpty ? 'New question' : text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: invalid
              ? Icon(Icons.error_outline, color: colors.error)
              : null,
        );
      },
    );
  }
}

class _AddQuestionButton extends StatelessWidget {
  const _AddQuestionButton({required this.viewModel});

  final PackEditorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: viewModel.canAddQuestion ? viewModel.addQuestion : null,
      icon: const Icon(Icons.add),
      label: Text(
        viewModel.canAddQuestion
            ? 'Add question'
            : 'Limit of ${PackEditorLimits.maxQuestions} questions reached',
      ),
    );
  }
}
