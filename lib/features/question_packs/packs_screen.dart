import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/theme_extensions.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../core/widgets/error_state_widget.dart';
import '../../core/widgets/loading_state_widget.dart';
import '../../domain/models/question_pack.dart';
import '../../services/voice/command_parser.dart';
import '../game_shared/voice_mic_button.dart';
import 'pack_actions.dart';
import 'packs_view_model.dart';
import 'widgets/pack_detail_pane.dart';
import 'widgets/pack_list_tile.dart';

/// Width of the list next to the detail pane in the wide layout.
const double _wideListWidth = 380;

/// The Question Packs list. Owner: Member C (C-03).
///
/// Phone: a list; tapping a pack opens it on its own screen.
/// Wide (tablet or landscape): the list on the left and the selected
/// pack's details on the right.
class PacksScreen extends StatelessWidget {
  const PacksScreen({required this.navigation, this.onToggleTheme, super.key});

  final PackNavigation navigation;
  final ValueChanged<Brightness>? onToggleTheme;

  /// B-15: "new pack" and "play" with the name of a pack.
  List<VoiceCommand> _voiceCommands(PacksViewModel viewModel) {
    final commands = <VoiceCommand>[
      VoiceCommand(
        phrases: const <String>['new pack', 'create pack'],
        action: navigation.onCreate,
      ),
    ];
    for (final pack in viewModel.allPacks) {
      commands.add(
        VoiceCommand(
          phrases: <String>['play ${pack.title}'],
          action: () => navigation.onPlay(pack),
        ),
      );
    }
    return commands;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final viewModel = context.watch<PacksViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Question packs'),
        actions: <Widget>[
          VoiceMicButton(commands: _voiceCommands(viewModel)),
          if (navigation.onImport != null)
            IconButton(
              tooltip: 'Import a pack by code',
              icon: const Icon(Icons.download),
              onPressed: navigation.onImport,
            ),
          if (onToggleTheme != null)
            IconButton(
              tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
              icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
              onPressed: () => onToggleTheme!(theme.brightness),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: navigation.onCreate,
        icon: const Icon(Icons.add),
        label: const Text('New pack'),
      ),
      body: SafeArea(child: _body(context, viewModel)),
    );
  }

  Widget _body(BuildContext context, PacksViewModel viewModel) {
    switch (viewModel.status) {
      case PacksStatus.loading:
        return const LoadingStateWidget(message: 'Loading packs...');
      case PacksStatus.error:
        return ErrorStateWidget(
          message: viewModel.errorMessage ?? 'Could not load the packs.',
          onRetry: () => unawaited(viewModel.load()),
        );
      case PacksStatus.ready:
        return ResponsiveLayout(
          phone: _PacksList(navigation: navigation, wide: false),
          wide: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                width: _wideListWidth,
                child: _PacksList(navigation: navigation, wide: true),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: _SelectedPackPane(navigation: navigation)),
            ],
          ),
        );
    }
  }
}

class _PacksList extends StatelessWidget {
  const _PacksList({required this.navigation, required this.wide});

  final PackNavigation navigation;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();
    final viewModel = context.watch<PacksViewModel>();
    final packs = viewModel.visiblePacks;
    final selectedId = wide ? viewModel.selectedPack?.id : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.fromLTRB(spacing.md, spacing.md, spacing.md, 0),
          child: SegmentedButton<PacksFilter>(
            segments: <ButtonSegment<PacksFilter>>[
              ButtonSegment<PacksFilter>(
                value: PacksFilter.all,
                label: Text('All (${viewModel.allPacks.length})'),
              ),
              const ButtonSegment<PacksFilter>(
                value: PacksFilter.mine,
                label: Text('Mine'),
              ),
              const ButtonSegment<PacksFilter>(
                value: PacksFilter.imported,
                label: Text('Imported'),
              ),
            ],
            selected: <PacksFilter>{viewModel.filter},
            showSelectedIcon: false,
            onSelectionChanged: (selection) =>
                viewModel.setFilter(selection.single),
          ),
        ),
        Expanded(
          child: packs.isEmpty
              ? EmptyStateWidget(message: _emptyMessage(viewModel.filter))
              : ListView.separated(
                  key: PageStorageKey<String>('packs-list-$wide'),
                  padding: EdgeInsets.fromLTRB(
                    spacing.md,
                    spacing.md,
                    spacing.md,
                    spacing.xl * 3,
                  ),
                  itemCount: packs.length,
                  separatorBuilder: (_, _) => SizedBox(height: spacing.sm),
                  itemBuilder: (context, index) {
                    final pack = packs[index];
                    return PackListTile(
                      pack: pack,
                      selected: pack.id == selectedId,
                      onTap: () => wide
                          ? viewModel.select(pack.id)
                          : navigation.onOpenDetail(pack),
                      onAction: (action) => unawaited(
                        runPackAction(
                          context: context,
                          viewModel: viewModel,
                          navigation: navigation,
                          pack: pack,
                          action: action,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  static String _emptyMessage(PacksFilter filter) => switch (filter) {
    PacksFilter.all => 'No packs yet. Tap "New pack" to create one.',
    PacksFilter.mine => 'You have not created a pack yet.',
    PacksFilter.imported =>
      'No imported packs. Ask a friend for a code and tap Import.',
  };
}

class _SelectedPackPane extends StatelessWidget {
  const _SelectedPackPane({required this.navigation});

  final PackNavigation navigation;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PacksViewModel>();
    final QuestionPack? pack = viewModel.selectedPack;
    if (pack == null) {
      return const EmptyStateWidget(message: 'Select a pack to see it here.');
    }
    return PackDetailPane(
      pack: pack,
      onAction: (action) => unawaited(
        runPackAction(
          context: context,
          viewModel: viewModel,
          navigation: navigation,
          pack: pack,
          action: action,
        ),
      ),
    );
  }
}
