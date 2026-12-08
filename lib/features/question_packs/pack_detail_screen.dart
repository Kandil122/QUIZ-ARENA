import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/empty_state_widget.dart';
import '../../core/widgets/error_state_widget.dart';
import '../../core/widgets/loading_state_widget.dart';
import 'pack_actions.dart';
import 'packs_view_model.dart';
import 'widgets/pack_detail_pane.dart';

/// One pack on its own screen (phone layout, or opened by a link).
/// Owner: Member C (C-03).
class PackDetailScreen extends StatelessWidget {
  const PackDetailScreen({
    required this.packId,
    required this.navigation,
    required this.onDeleted,
    super.key,
  });

  final String packId;
  final PackNavigation navigation;

  /// Called after the pack was deleted, usually to go back to the list.
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PacksViewModel>();
    final pack = viewModel.packById(packId);

    return Scaffold(
      appBar: AppBar(title: Text(pack?.title ?? 'Question pack')),
      body: SafeArea(
        child: switch (viewModel.status) {
          PacksStatus.loading => const LoadingStateWidget(
            message: 'Loading pack...',
          ),
          PacksStatus.error => ErrorStateWidget(
            message: viewModel.errorMessage ?? 'Could not load the pack.',
            onRetry: () => unawaited(viewModel.load(selectId: packId)),
          ),
          PacksStatus.ready when pack == null => const EmptyStateWidget(
            message: 'This pack was not found. It may have been deleted.',
          ),
          PacksStatus.ready => PackDetailPane(
            pack: pack!,
            onAction: (action) => unawaited(() async {
              final deleted = await runPackAction(
                context: context,
                viewModel: viewModel,
                navigation: navigation,
                pack: pack,
                action: action,
              );
              if (deleted) onDeleted();
            }()),
          ),
        },
      ),
    );
  }
}
