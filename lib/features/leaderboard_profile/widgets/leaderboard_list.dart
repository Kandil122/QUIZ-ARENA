import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../leaderboard_view_model.dart';
import 'leaderboard_row.dart';
import 'state_message.dart';

/// One leaderboard (global or weekly): loading, error, empty, or the
/// ranked rows. When the current player is signed in but not in the list,
/// a note at the bottom says so.
class LeaderboardList extends StatelessWidget {
  const LeaderboardList({
    required this.viewModel,
    required this.tab,
    required this.emptyMessage,
    super.key,
  });

  final LeaderboardViewModel viewModel;
  final LeaderboardTab tab;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    final state = viewModel.stateOf(tab);

    if (state.loading) {
      return const LoadingStateWidget(message: 'Loading rankings');
    }
    if (state.errorMessage != null) {
      return ErrorStateWidget(
        key: Key('leaderboard-error-${tab.name}'),
        message: state.errorMessage!,
        onRetry: () => viewModel.retry(tab),
      );
    }
    if (state.isEmpty) {
      return StateMessage(
        icon: Icons.emoji_events_outlined,
        message: emptyMessage,
      );
    }

    final showNotRanked =
        viewModel.currentUid != null &&
        viewModel.currentPlayerEntry(tab) == null;

    return Column(
      children: <Widget>[
        Expanded(
          child: ListView.separated(
            key: PageStorageKey<String>('leaderboard-${tab.name}'),
            padding: EdgeInsets.all(spacing.md),
            itemCount: state.entries.length,
            separatorBuilder: (_, _) => SizedBox(height: spacing.sm),
            itemBuilder: (context, index) {
              final entry = state.entries[index];
              return LeaderboardRow(
                key: ValueKey<String>('leaderboard-${tab.name}-${entry.uid}'),
                entry: entry,
                isCurrentPlayer: viewModel.isCurrentPlayer(entry),
              );
            },
          ),
        ),
        if (showNotRanked)
          Material(
            color: theme.colorScheme.surfaceContainerHighest,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.all(spacing.md),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.info_outline,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Text(
                        tab == LeaderboardTab.weekly
                            ? 'You are not ranked this week yet. '
                                  'Finish a game to join.'
                            : 'You are not in the top '
                                  '${viewModel.limit} yet. Keep playing!',
                        key: Key('leaderboard-not-ranked-${tab.name}'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
