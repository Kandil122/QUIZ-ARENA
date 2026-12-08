import 'package:flutter/material.dart';

import '../../game_shared/game_theme.dart';
import '../results_view_model.dart';

/// Ranking of the players. Tap one to see their review.
class PlayerSelector extends StatelessWidget {
  const PlayerSelector({
    required this.players,
    required this.selectedId,
    required this.onSelected,
    super.key,
  });

  final List<PlayerSummary> players;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = context.spacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Players', style: theme.textTheme.titleMedium),
        SizedBox(height: spacing.sm),
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.sm,
          children: <Widget>[
            for (var i = 0; i < players.length; i++)
              ChoiceChip(
                key: ValueKey<String>('player-chip-${players[i].playerId}'),
                label: Text(
                  '${i + 1}. ${players[i].nickname} - ${players[i].points}',
                ),
                selected: players[i].playerId == selectedId,
                onSelected: (_) => onSelected(players[i].playerId),
              ),
          ],
        ),
      ],
    );
  }
}
