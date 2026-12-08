import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../domain/models/game_mode.dart';
import '../../../domain/models/match.dart';
import '../profile_view_model.dart';
import 'state_message.dart';

/// The player's finished games, newest first. Opening a game's review is
/// added in D-16 (#64) through [onOpenMatch].
class ProfileHistoryTab extends StatelessWidget {
  const ProfileHistoryTab({
    required this.viewModel,
    this.onOpenMatch,
    super.key,
  });

  final ProfileViewModel viewModel;
  final ValueChanged<Match>? onOpenMatch;

  @override
  Widget build(BuildContext context) {
    if (viewModel.uid == null) {
      return const StateMessage(
        icon: Icons.history,
        message: 'Sign in or play as a guest to see your games.',
      );
    }
    final state = viewModel.history;
    if (state.loading) {
      return const LoadingStateWidget(message: 'Loading games');
    }
    if (state.errorMessage != null) {
      return ErrorStateWidget(
        message: state.errorMessage!,
        onRetry: viewModel.loadHistory,
      );
    }
    final games = state.value!;
    if (games.isEmpty) {
      return const StateMessage(
        key: Key('profile-history-empty'),
        icon: Icons.history,
        message: 'No games yet. Your finished games will show up here.',
      );
    }

    final spacing = Theme.of(context).extension<AppSpacing>()!;
    return ListView.separated(
      key: const PageStorageKey<String>('profile-history'),
      padding: EdgeInsets.all(spacing.md),
      itemCount: games.length,
      separatorBuilder: (_, _) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) => _MatchCard(
        key: ValueKey<String>('profile-match-${games[index].id}'),
        match: games[index],
        title: _title(games[index]),
        onTap: onOpenMatch == null ? null : () => onOpenMatch!(games[index]),
      ),
    );
  }

  String _title(Match match) =>
      viewModel.categoryName(match.categoryId) ??
      switch (match.mode) {
        GameMode.pack => 'Custom pack',
        GameMode.daily => 'Daily challenge',
        _ => 'Any category',
      };
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({
    required this.match,
    required this.title,
    this.onTap,
    super.key,
  });

  final Match match;
  final String title;
  final VoidCallback? onTap;

  static final DateFormat _date = DateFormat.yMMMd();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;

    final details = <String>[
      _modeLabel(match),
      if (match.difficulty != null) _capitalise(match.difficulty!),
      _date.format(match.finishedAt.toLocal()),
    ].join(' · ');

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.md),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(spacing.md),
          child: Row(
            children: <Widget>[
              CircleAvatar(
                backgroundColor: colors.secondaryContainer,
                foregroundColor: colors.onSecondaryContainer,
                child: Icon(_modeIcon(match.mode)),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      details,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: spacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    '${match.correctCount}/${match.totalQuestions}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                  Text(
                    '${match.points} pts',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _modeLabel(Match match) => switch (match.mode) {
    GameMode.solo => 'Solo',
    GameMode.passAndPlay => 'Pass and play · ${match.players.length} players',
    GameMode.challenge => 'Friend challenge',
    GameMode.pack => 'Pack',
    GameMode.daily => 'Daily',
  };

  static IconData _modeIcon(GameMode mode) => switch (mode) {
    GameMode.solo => Icons.person_outline,
    GameMode.passAndPlay => Icons.groups_outlined,
    GameMode.challenge => Icons.sports_kabaddi_outlined,
    GameMode.pack => Icons.style_outlined,
    GameMode.daily => Icons.today_outlined,
  };

  static String _capitalise(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}
