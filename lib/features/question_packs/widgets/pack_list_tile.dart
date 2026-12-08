import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../domain/models/question_pack.dart';

/// The actions offered for a pack.
enum PackAction { play, edit, share, delete }

/// One pack in the list: title, question count, mine/imported and a menu
/// with the pack actions.
class PackListTile extends StatelessWidget {
  const PackListTile({
    required this.pack,
    required this.onTap,
    required this.onAction,
    this.selected = false,
    super.key,
  });

  final QuestionPack pack;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<PackAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radii = theme.extension<AppRadii>() ?? const AppRadii.light();

    return Card(
      elevation: 0,
      color: selected ? colors.secondaryContainer : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.md),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        selected: selected,
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: pack.isImported
              ? colors.tertiaryContainer
              : colors.primaryContainer,
          foregroundColor: pack.isImported
              ? colors.onTertiaryContainer
              : colors.onPrimaryContainer,
          child: Icon(pack.isImported ? Icons.download_done : Icons.edit_note),
        ),
        title: Text(
          pack.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium,
        ),
        subtitle: Text(
          packSubtitle(pack),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<PackAction>(
          tooltip: 'Pack actions',
          onSelected: onAction,
          itemBuilder: (context) => <PopupMenuEntry<PackAction>>[
            PopupMenuItem<PackAction>(
              value: PackAction.play,
              enabled: pack.isPlayable,
              child: const ListTile(
                leading: Icon(Icons.play_arrow),
                title: Text('Play'),
              ),
            ),
            PopupMenuItem<PackAction>(
              value: PackAction.edit,
              enabled: !pack.isImported,
              child: const ListTile(
                leading: Icon(Icons.edit_outlined),
                title: Text('Edit'),
              ),
            ),
            const PopupMenuItem<PackAction>(
              value: PackAction.share,
              child: ListTile(
                leading: Icon(Icons.share_outlined),
                title: Text('Share'),
              ),
            ),
            const PopupMenuItem<PackAction>(
              value: PackAction.delete,
              child: ListTile(
                leading: Icon(Icons.delete_outline),
                title: Text('Delete'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "5 questions · Imported", "3 questions · Shared as QZ7K2M", ...
String packSubtitle(QuestionPack pack) {
  final count = pack.questions.length;
  final questions = '$count ${count == 1 ? 'question' : 'questions'}';
  if (pack.isImported) return '$questions · Imported';
  if (pack.shareCode != null) return '$questions · Shared as ${pack.shareCode}';
  return '$questions · My pack';
}
