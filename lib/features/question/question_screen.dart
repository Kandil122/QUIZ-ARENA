import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/responsive/responsive_layout.dart';
import '../game_shared/game_status_views.dart';
import '../game_shared/game_theme.dart';
import '../game_shared/results_link.dart';
import '../game_shared/theme_toggle_button.dart';
import '../game_shared/wide_fallback.dart';
import 'game_view_model.dart';
import 'hand_off_view.dart';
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
    final viewModel = context.watch<GameViewModel>();
    final ready = viewModel.loadState == GameLoadState.ready;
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

  Widget _buildBody(BuildContext context, GameViewModel viewModel) {
    switch (viewModel.loadState) {
      case GameLoadState.loading:
        return const Center(child: CircularProgressIndicator());
      case GameLoadState.error:
        return GameErrorView(
          message: viewModel.errorMessage ?? 'Something went wrong.',
          onRetry: viewModel.load,
        );
      case GameLoadState.ready:
        if (viewModel.isHandOff) {
          return HandOffView(
            playerName: viewModel.playerName,
            onReady: viewModel.confirmHandOff,
          );
        }
        void onSpeak() => _showSoon(context, 'Reading aloud comes later.');
        void onListen() => _showSoon(context, 'Voice answers come later.');
        void onFinish() {
          final matchId = viewModel.resultsMatchId;
          if (matchId != null) context.go(resultsLocation(matchId));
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

  final GameViewModel viewModel;
  final VoidCallback onSpeak;
  final VoidCallback onListen;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    // The Next button stays at the bottom, so it is never hidden below
    // the scrolling part on a small phone.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(spacing.md),
            children: <Widget>[
              QuestionStatusBar(viewModel: viewModel),
              SizedBox(height: spacing.md),
              QuestionCard(question: viewModel.current),
              SizedBox(height: spacing.md),
              AnswerOptions(viewModel: viewModel),
              FeedbackText(viewModel: viewModel),
              SizedBox(height: spacing.sm),
              LifelineBar(
                viewModel: viewModel,
                onSpeak: onSpeak,
                onListen: onListen,
              ),
            ],
          ),
        ),
        if (viewModel.answered)
          Padding(
            padding: EdgeInsets.fromLTRB(
              spacing.md,
              spacing.sm,
              spacing.md,
              spacing.md,
            ),
            child: NextButton(viewModel: viewModel, onFinish: onFinish),
          ),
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

  final GameViewModel viewModel;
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: ListView(
                  padding: EdgeInsets.all(spacing.md),
                  children: <Widget>[
                    AnswerOptions(viewModel: viewModel, columns: 2),
                    FeedbackText(viewModel: viewModel),
                    SizedBox(height: spacing.sm),
                    LifelineBar(
                      viewModel: viewModel,
                      onSpeak: onSpeak,
                      onListen: onListen,
                    ),
                  ],
                ),
              ),
              if (viewModel.answered)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    spacing.md,
                    spacing.sm,
                    spacing.md,
                    spacing.md,
                  ),
                  child: NextButton(viewModel: viewModel, onFinish: onFinish),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A short line under the answers: right, wrong or time is up.
class FeedbackText extends StatelessWidget {
  const FeedbackText({required this.viewModel, super.key});

  final GameViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final text = viewModel.feedback;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: context.spacing.sm),
      child: Text(
        text,
        key: const ValueKey<String>('feedback'),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}

/// "Next question", or "See results" on the last question. The last
/// button waits until the game is saved.
class NextButton extends StatelessWidget {
  const NextButton({
    required this.viewModel,
    required this.onFinish,
    super.key,
  });

  final GameViewModel viewModel;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    if (!viewModel.isFinished) {
      return FilledButton(
        onPressed: viewModel.next,
        child: const Text('Next question'),
      );
    }
    switch (viewModel.saveState) {
      case SaveState.saved:
        return FilledButton(
          onPressed: onFinish,
          child: const Text('See results'),
        );
      case SaveState.failed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              viewModel.saveError ?? 'The game could not be saved.',
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.spacing.sm),
            FilledButton(
              onPressed: viewModel.retrySave,
              child: const Text('Try saving again'),
            ),
          ],
        );
      case SaveState.notSaved:
      case SaveState.saving:
        return const FilledButton(
          onPressed: null,
          child: Text('Saving your game...'),
        );
    }
  }
}
