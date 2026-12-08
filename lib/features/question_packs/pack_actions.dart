import 'package:flutter/material.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/question_pack.dart';
import 'packs_view_model.dart';
import 'widgets/pack_dialogs.dart';
import 'widgets/pack_list_tile.dart';

/// Where the pack screens navigate to. The route fills these in, so the
/// screens never know about routes.
class PackNavigation {
  const PackNavigation({
    required this.onPlay,
    required this.onEdit,
    required this.onCreate,
    required this.onOpenDetail,
    this.onImport,
  });

  final ValueChanged<QuestionPack> onPlay;
  final ValueChanged<QuestionPack> onEdit;
  final VoidCallback onCreate;

  /// Opens the import-by-code screen. Null hides the import button.
  final VoidCallback? onImport;

  /// Phone layout only: open the pack on its own screen.
  final ValueChanged<QuestionPack> onOpenDetail;
}

/// Runs [action] on [pack]: navigation for play/edit, dialogs for share and
/// delete. Returns true when the pack was deleted.
Future<bool> runPackAction({
  required BuildContext context,
  required PacksViewModel viewModel,
  required PackNavigation navigation,
  required QuestionPack pack,
  required PackAction action,
}) async {
  switch (action) {
    case PackAction.play:
      navigation.onPlay(pack);
      return false;
    case PackAction.edit:
      navigation.onEdit(pack);
      return false;
    case PackAction.share:
      try {
        final code = await viewModel.share(pack.id);
        if (context.mounted) await showShareCodeDialog(context, code);
      } on AppException catch (error) {
        if (context.mounted) _showError(context, error.message);
      }
      return false;
    case PackAction.delete:
      if (!await confirmDeletePack(context, pack)) return false;
      try {
        await viewModel.delete(pack.id);
      } on AppException catch (error) {
        if (context.mounted) _showError(context, error.message);
        return false;
      }
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text('Deleted "${pack.title}"')));
      }
      return true;
  }
}

void _showError(BuildContext context, String message) {
  ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(message)));
}
