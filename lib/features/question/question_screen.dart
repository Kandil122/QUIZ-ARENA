import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/responsive/responsive_layout.dart';
import '../game_shared/game_status_views.dart';
import '../game_shared/game_theme.dart';
import '../game_shared/results_link.dart';
import '../game_shared/theme_toggle_button.dart';
import '../game_shared/wide_fallback.dart';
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
        void onSpeak() => _showSoon(context, 'Reading aloud comes later.');
        void onListen() => _showSoon(context, 'Voice answers come later.');
        void onFinish() {
          context.go(resultsLocation(viewModel.resultsMatchId));
        }
        final phone = _PhoneBody(
          viewModel: viewModel,
          onSpeak: onSpeak,
          onListen: onListen,
          onFinish: onFinish,
        );
        return ResponsiveLayout(
          phone: phone,
          wide: WideOrFallback(
            wide: _WideBody(
              viewModel: viewModel,
              onSpeak: onSpeak,
              onListen: onListen,
              onFinish: onFinish,
            ),
            fallback: phone,
          ),
        );
    }
  }

  void _showSoon(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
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
        LifelineBar(viewModel: viewModel, onSpeak: onSpeak, onListen: onListen),
        if (viewModel.answered) ...<Widget>[
          SizedBox(height: spacing.md),
          NextButton(viewModel: viewModel, onFinish: onFinish),
        ],
      ],
    );
  }
}

/// Wide and landscape: question and status on the left, answers 2x2 and
/// the lifelines on the right.
class _WideBody extends StatelessWidget {
  const _WideBody({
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(spacing.md),
            children: <Widget>[
              QuestionStatusBar(viewModel: viewModel),
              SizedBox(height: spacing.md),
              QuestionCard(question: viewModel.current),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(spacing.md),
            children: <Widget>[
              AnswerOptions(viewModel: viewModel, columns: 2),
              SizedBox(height: spacing.sm),
              LifelineBar(
                viewModel: viewModel,
                onSpeak: onSpeak,
                onListen: onListen,
              ),
              if (viewModel.answered) ...<Widget>[
                SizedBox(height: spacing.md),
                NextButton(viewModel: viewModel, onFinish: onFinish),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// "Next question", or "See results" on the last question.
class NextButton extends StatelessWidget {
  const NextButton({
    required this.viewModel,
    required this.onFinish,
    super.key,
  });

  final QuestionViewModel viewModel;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: viewModel.isLast ? onFinish : viewModel.next,
      child: Text(viewModel.isLast ? 'See results' : 'Next question'),
    );
  }
}
