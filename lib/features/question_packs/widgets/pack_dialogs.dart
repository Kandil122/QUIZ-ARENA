import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../domain/models/question_pack.dart';

/// Asks before deleting [pack]. Returns true when the player confirms.
Future<bool> confirmDeletePack(BuildContext context, QuestionPack pack) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete pack?'),
      content: Text(
        '"${pack.title}" and its ${pack.questions.length} questions will be '
        'removed from this device.',
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Shows the share [code] with a copy button.
Future<void> showShareCodeDialog(BuildContext context, String code) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();
      return AlertDialog(
        title: const Text('Pack shared'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text('Friends can import it with this code:'),
            SizedBox(height: spacing.md),
            SelectableText(code, style: theme.textTheme.displaySmall),
          ],
        ),
        actions: <Widget>[
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (!context.mounted) return;
              ScaffoldMessenger.maybeOf(context)
                  ?.showSnackBar(const SnackBar(content: Text('Code copied')));
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      );
    },
  );
}
