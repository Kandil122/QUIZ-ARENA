import 'package:flutter/material.dart';

import '../game_shared/game_theme.dart';

/// Pass-and-play: shown before every turn, so the next player does not see
/// the answer of the player before. The timer starts after the button.
class HandOffView extends StatelessWidget {
  const HandOffView({
    required this.playerName,
    required this.onReady,
    super.key,
  });

  final String playerName;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.swap_horiz,
              size: spacing.xl,
              color: theme.colorScheme.primary,
            ),
            SizedBox(height: spacing.md),
            Text(
              'Pass the phone to $playerName',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            SizedBox(height: spacing.sm),
            Text(
              'The timer starts when you are ready.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            SizedBox(height: spacing.lg),
            FilledButton(
              key: const ValueKey<String>('hand-off-ready'),
              onPressed: onReady,
              child: const Text("I'm ready"),
            ),
          ],
        ),
      ),
    );
  }
}
