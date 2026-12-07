import 'package:flutter/material.dart';

import '../../game_shared/game_theme.dart';
import '../question_view_model.dart';
import 'answer_option_tile.dart';

const List<String> _letters = <String>['A', 'B', 'C', 'D'];

/// The four answer options, one under the other.
class AnswerOptions extends StatelessWidget {
  const AnswerOptions({required this.viewModel, super.key});

  final QuestionViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final options = viewModel.current.options;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < options.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: spacing.sm),
            child: AnswerOptionTile(
              key: ValueKey<String>('answer-option-$i'),
              letter: _letters[i],
              text: options[i],
              status: viewModel.statusOf(i),
              onTap: () => viewModel.selectOption(i),
            ),
          ),
      ],
    );
  }
}
