import 'package:flutter/material.dart';

import '../../game_shared/game_theme.dart';

/// Play again, challenge a friend, and back home.
class ResultsActions extends StatelessWidget {
  const ResultsActions({
    required this.onPlayAgain,
    required this.onChallenge,
    required this.onHome,
    this.showChallenge = true,
    super.key,
  });

  final VoidCallback onPlayAgain;
  final VoidCallback onChallenge;
  final VoidCallback onHome;

  /// Guests do not challenge friends (D-09).
  final bool showChallenge;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FilledButton.icon(
          onPressed: onPlayAgain,
          icon: const Icon(Icons.replay),
          label: const Text('Play again'),
        ),
        if (showChallenge) ...<Widget>[
          SizedBox(height: spacing.sm),
          OutlinedButton.icon(
            onPressed: onChallenge,
            icon: const Icon(Icons.people),
            label: const Text('Challenge a friend'),
          ),
        ],
        SizedBox(height: spacing.sm),
        TextButton.icon(
          onPressed: onHome,
          icon: const Icon(Icons.home),
          label: const Text('Home'),
        ),
      ],
    );
  }
}
