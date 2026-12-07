import 'package:flutter/material.dart';

import '../../game_shared/game_theme.dart';
import '../question_view_model.dart';
import 'answer_option_tile.dart';

const List<String> _letters = <String>['A', 'B', 'C', 'D'];

/// The four answer options: one column on a phone, a 2x2 grid when wide.
class AnswerOptions extends StatelessWidget {
  const AnswerOptions({
    required this.viewModel,
    this.columns = 1,
    super.key,
  }) : assert(columns == 1 || columns == 2);

  final QuestionViewModel viewModel;
  final int columns;

  Widget _tile(int i) {
    return AnswerOptionTile(
      key: ValueKey<String>('answer-option-$i'),
      letter: _letters[i],
      text: viewModel.current.options[i],
      status: viewModel.statusOf(i),
      onTap: () => viewModel.selectOption(i),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final count = viewModel.current.options.length;
    final rows = <Widget>[];
    for (var start = 0; start < count; start += columns) {
      final cells = <Widget>[];
      for (var i = start; i < start + columns; i++) {
        if (cells.isNotEmpty) cells.add(SizedBox(width: spacing.sm));
        cells.add(Expanded(child: i < count ? _tile(i) : const SizedBox()));
      }
      rows.add(
        Padding(
          padding: EdgeInsets.only(bottom: spacing.sm),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: cells,
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}
