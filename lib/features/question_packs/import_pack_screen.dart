import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/responsive/breakpoints.dart';
import '../../core/theme/theme_extensions.dart';
import '../../domain/models/question_pack.dart';
import 'import_pack_view_model.dart';

/// Width of the code form in the wide layout.
const double _wideFormWidth = 420;

/// Imports a friend's pack by its 6-character share code.
/// Owner: Member C (C-04).
///
/// Phone: the code form with the result below it.
/// Wide (tablet or landscape): the code form on the left, the result or
/// how-it-works help on the right.
class ImportPackScreen extends StatelessWidget {
  const ImportPackScreen({
    required this.onOpenPack,
    required this.onPlayPack,
    super.key,
  });

  /// Shows the imported pack.
  final ValueChanged<QuestionPack> onOpenPack;

  /// Starts a game with the imported pack.
  final ValueChanged<QuestionPack> onPlayPack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();
    final viewModel = context.watch<ImportPackViewModel>();

    final form = _CodeForm(viewModel: viewModel);
    final result = _ResultPane(
      viewModel: viewModel,
      onOpenPack: onOpenPack,
      onPlayPack: onPlayPack,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Import a pack')),
      body: SafeArea(
        child: isWideLayout(context)
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(
                    width: _wideFormWidth,
                    child: ListView(
                      padding: EdgeInsets.all(spacing.lg),
                      children: <Widget>[form],
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.all(spacing.lg),
                      children: <Widget>[result],
                    ),
                  ),
                ],
              )
            : ListView(
                padding: EdgeInsets.all(spacing.md),
                children: <Widget>[
                  form,
                  SizedBox(height: spacing.lg),
                  result,
                ],
              ),
      ),
    );
  }
}

class _CodeForm extends StatelessWidget {
  const _CodeForm({required this.viewModel});

  final ImportPackViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Icon(Icons.qr_code_2, size: 48, color: colors.primary),
        SizedBox(height: spacing.sm),
        Text(
          "Enter a friend's pack code",
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        SizedBox(height: spacing.xs),
        Text(
          'They find it under Share on their pack. The pack is saved on '
          'this device so you can play it offline.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: spacing.lg),
        TextField(
          key: const ValueKey<String>('import-code'),
          controller: viewModel.code,
          enabled: !viewModel.isImporting,
          autofocus: viewModel.status == ImportPackStatus.idle,
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          maxLength: ImportPackViewModel.codeLength,
          style: theme.textTheme.headlineMedium?.copyWith(letterSpacing: 8),
          inputFormatters: <TextInputFormatter>[
            _UpperCaseFormatter(),
            FilteringTextInputFormatter.allow(
              RegExp('[${ImportPackViewModel.codeAlphabet}]'),
            ),
          ],
          onSubmitted: (_) => unawaited(viewModel.importPack()),
          decoration: InputDecoration(
            labelText: 'Pack code',
            hintText: 'QZ7K2M',
            border: const OutlineInputBorder(),
            errorText: viewModel.status == ImportPackStatus.error
                ? viewModel.errorMessage
                : null,
          ),
        ),
        SizedBox(height: spacing.sm),
        FilledButton.icon(
          onPressed: viewModel.canImport
              ? () => unawaited(viewModel.importPack())
              : null,
          icon: viewModel.isImporting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download),
          label: Text(viewModel.isImporting ? 'Importing...' : 'Import'),
        ),
      ],
    );
  }
}

class _ResultPane extends StatelessWidget {
  const _ResultPane({
    required this.viewModel,
    required this.onOpenPack,
    required this.onPlayPack,
  });

  final ImportPackViewModel viewModel;
  final ValueChanged<QuestionPack> onOpenPack;
  final ValueChanged<QuestionPack> onPlayPack;

  @override
  Widget build(BuildContext context) {
    final pack = viewModel.imported;
    if (pack == null || viewModel.status != ImportPackStatus.imported) {
      return const _HowItWorks();
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();
    final radii = theme.extension<AppRadii>() ?? const AppRadii.light();
    final quizColors = theme.extension<QuizColors>() ?? QuizColors.light;
    final count = pack.questions.length;

    return Card(
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.lg),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.check_circle, color: quizColors.correct),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Text(
                    'Pack imported',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: quizColors.correct,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: spacing.md),
            Text(pack.title, style: theme.textTheme.headlineSmall),
            if (pack.description.isNotEmpty) ...<Widget>[
              SizedBox(height: spacing.xs),
              Text(
                pack.description,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            SizedBox(height: spacing.sm),
            Wrap(
              spacing: spacing.xs,
              runSpacing: spacing.xs,
              children: <Widget>[
                Chip(
                  avatar: const Icon(Icons.help_outline),
                  label: Text(
                    '$count ${count == 1 ? 'question' : 'questions'}',
                  ),
                ),
                if (pack.shareCode != null)
                  Chip(
                    avatar: const Icon(Icons.qr_code_2),
                    label: Text('Code ${pack.shareCode}'),
                  ),
              ],
            ),
            SizedBox(height: spacing.lg),
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: pack.isPlayable ? () => onPlayPack(pack) : null,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Play now'),
                ),
                OutlinedButton.icon(
                  onPressed: () => onOpenPack(pack),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('View pack'),
                ),
                TextButton.icon(
                  onPressed: viewModel.reset,
                  icon: const Icon(Icons.add),
                  label: const Text('Import another'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    Widget step(IconData icon, String text) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: colors.secondaryContainer,
        foregroundColor: colors.onSecondaryContainer,
        child: Icon(icon),
      ),
      title: Text(text),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('How it works', style: theme.textTheme.titleMedium),
        step(Icons.share_outlined, 'Your friend taps Share on their pack.'),
        step(Icons.keyboard_outlined, 'Type the 6-character code here.'),
        step(Icons.download_done, 'The pack appears under Imported.'),
      ],
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}
