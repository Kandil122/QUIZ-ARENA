import 'package:flutter/material.dart';

import '../../game_shared/game_theme.dart';
import '../question_view_model.dart';

/// 50/50 and skip, with the speaker and microphone buttons.
class LifelineBar extends StatelessWidget {
  const LifelineBar({
    required this.viewModel,
    required this.onSpeak,
    required this.onListen,
    super.key,
  });

  final QuestionViewModel viewModel;
  final VoidCallback onSpeak;
  final VoidCallback onListen;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton.icon(
            onPressed: viewModel.canUseFiftyFifty
                ? viewModel.useFiftyFifty
                : null,
            icon: const Icon(Icons.content_cut),
            label: const Text('50/50'),
          ),
        ),
        SizedBox(width: spacing.sm),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: viewModel.canSkip ? viewModel.skip : null,
            icon: const Icon(Icons.skip_next),
            label: const Text('Skip'),
          ),
        ),
        SizedBox(width: spacing.sm),
        IconButton.filledTonal(
          onPressed: onSpeak,
          tooltip: 'Read the question aloud',
          icon: const Icon(Icons.volume_up),
        ),
        IconButton.filledTonal(
          onPressed: onListen,
          tooltip: 'Answer by voice',
          icon: const Icon(Icons.mic),
        ),
      ],
    );
  }
}
