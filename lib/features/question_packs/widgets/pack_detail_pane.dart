import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../domain/models/question_pack.dart';
import 'pack_list_tile.dart';

/// Details of one pack with its actions. Shown on the right in the wide
/// layout and as the body of the pack screen on phones.
///
/// Only the question texts are listed, never the answers, so an imported
/// pack can still be played fairly.
class PackDetailPane extends StatelessWidget {
  const PackDetailPane({required this.pack, required this.onAction, super.key});

  final QuestionPack pack;
  final ValueChanged<PackAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();

    return ListView(
      key: PageStorageKey<String>('pack-detail-${pack.id}'),
      padding: EdgeInsets.all(spacing.lg),
      children: <Widget>[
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
        SizedBox(height: spacing.md),
        Wrap(
          spacing: spacing.xs,
          runSpacing: spacing.xs,
          children: <Widget>[
            Chip(
              avatar: const Icon(Icons.help_outline),
              label: Text('${pack.questions.length} questions'),
            ),
            Chip(
              avatar: Icon(
                pack.isImported ? Icons.download_done : Icons.person_outline,
              ),
              label: Text(pack.isImported ? 'Imported' : 'My pack'),
            ),
            if (pack.shareCode != null)
              Chip(
                avatar: const Icon(Icons.qr_code_2),
                label: Text('Code ${pack.shareCode}'),
              ),
          ],
        ),
        if (!pack.isPlayable) ...<Widget>[
          SizedBox(height: spacing.md),
          Card(
            elevation: 0,
            color: colors.errorContainer,
            child: ListTile(
              leading: Icon(Icons.info_outline, color: colors.onErrorContainer),
              title: Text(
                'Add at least ${QuestionPack.minQuestionsToPlay} questions '
                'to play this pack.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
            ),
          ),
        ],
        SizedBox(height: spacing.lg),
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.sm,
          children: <Widget>[
            FilledButton.icon(
              onPressed: pack.isPlayable
                  ? () => onAction(PackAction.play)
                  : null,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Play'),
            ),
            OutlinedButton.icon(
              onPressed: pack.isImported
                  ? null
                  : () => onAction(PackAction.edit),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
            ),
            OutlinedButton.icon(
              onPressed: () => onAction(PackAction.share),
              icon: const Icon(Icons.share_outlined),
              label: const Text('Share'),
            ),
            TextButton.icon(
              onPressed: () => onAction(PackAction.delete),
              style: TextButton.styleFrom(foregroundColor: colors.error),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete'),
            ),
          ],
        ),
        SizedBox(height: spacing.lg),
        Text('Questions', style: theme.textTheme.titleMedium),
        SizedBox(height: spacing.xs),
        if (pack.questions.isEmpty)
          Text(
            'This pack has no questions yet.',
            style: theme.textTheme.bodyMedium,
          ),
        for (final question in pack.questions)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              radius: spacing.md,
              child: Text('${question.position + 1}'),
            ),
            title: Text(question.text),
          ),
      ],
    );
  }
}
