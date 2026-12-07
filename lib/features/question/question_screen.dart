import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router/route_names.dart';
import '../game_shared/game_status_views.dart';
import '../game_shared/game_theme.dart';
import '../game_shared/theme_toggle_button.dart';
import 'question_view_model.dart';
import 'widgets/answer_options.dart';
import 'widgets/lifeline_bar.dart';
import 'widgets/question_card.dart';
import 'widgets/question_status_bar.dart';

/// Question: the question, 4 answers, countdown, score, streak and the
/// lifelines. Voice buttons are placeholders until B-12 and B-13.
class QuestionScreen extends StatelessWidget {
  const QuestionScreen({this.onToggleTheme, super.key});

  final ValueChanged<Brightness>? onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<QuestionViewModel>();
    final ready = viewModel.loadState == QuestionLoadState.ready;
    final title = ready
        ? 'Question ${viewModel.questionNumber} of ${viewModel.totalQuestions}'
        : 'Question';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: <Widget>[ThemeToggleButton(onToggleTheme: onToggleTheme)],
      ),
      body: SafeArea(child: _buildBody(context, viewModel)),
    );
  }

  Widget _buildBody(BuildContext context, QuestionViewModel viewModel) {
    switch (viewModel.loadState) {
      case QuestionLoadState.loading:
        return const Center(child: CircularProgressIndicator());
      case QuestionLoadState.error:
        return GameErrorView(
          message: viewModel.errorMessage ?? 'Something went wrong.',
          onRetry: viewModel.load,
        );
      case QuestionLoadState.ready:
        return _PhoneBody(
          viewModel: viewModel,
          onSpeak: () => _showSoon(context, 'Reading aloud comes later.'),
          onListen: () => _showSoon(context, 'Voice answers come later.'),
          onFinish: () => context.go(RouteNames.results),
        );
    }
  }

  void _showSoon(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _PhoneBody extends StatelessWidget {
  const _PhoneBody({
    required this.viewModel,
    required this.onSpeak,
    required this.onListen,
    required this.onFinish,
  });

  final QuestionViewModel viewModel;
  final VoidCallback onSpeak;
  final VoidCallback onListen;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return ListView(
      padding: EdgeInsets.all(spacing.md),
      children: <Widget>[
        QuestionStatusBar(viewModel: viewModel),
        SizedBox(height: spacing.md),
        QuestionCard(question: viewModel.current),
        SizedBox(height: spacing.md),
        AnswerOptions(viewModel: viewModel),
        SizedBox(height: spacing.sm),
        LifelineBar(
          viewModel: viewModel,
          onSpeak: onSpeak,
          onListen: onListen,
        ),
        if (viewModel.answered) ...<Widget>[
          SizedBox(height: spacing.md),
          FilledButton(
            onPressed: viewModel.isLast ? onFinish : viewModel.next,
            child: Text(viewModel.isLast ? 'See results' : 'Next question'),
          ),
        ],
      ],
    );
  }
}
