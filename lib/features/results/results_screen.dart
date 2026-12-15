import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/router/route_names.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../core/widgets/loading_state_widget.dart';
import '../../domain/models/match.dart';
import '../../services/voice/command_parser.dart';
import '../challenges/challenge_builder.dart';
import '../game_shared/game_status_views.dart';
import '../game_shared/game_theme.dart';
import '../game_shared/theme_toggle_button.dart';
import '../game_shared/voice_mic_button.dart';
import '../game_shared/wide_fallback.dart';
import 'results_view_model.dart';
import 'widgets/player_selector.dart';
import 'widgets/results_actions.dart';
import 'widgets/review_list.dart';
import 'widgets/score_summary.dart';

/// Results & Review: final score, the breakdown, every answer, and the
/// buttons to play again, challenge a friend or go home.
class ResultsScreen extends StatelessWidget {
  const ResultsScreen({
    this.onToggleTheme,
    this.showChallenges = true,
    this.onChallenge,
    super.key,
  });

  final ValueChanged<Brightness>? onToggleTheme;

  /// Guests do not get the challenge button (D-09).
  final bool showChallenges;

  /// Opens D's "Challenge a friend" sheet for the shown match (D-13).
  final ValueChanged<Match>? onChallenge;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ResultsViewModel>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Results'),
        actions: <Widget>[
          VoiceMicButton(commands: _voiceCommands(context, viewModel)),
          ThemeToggleButton(onToggleTheme: onToggleTheme),
        ],
      ),
      body: SafeArea(child: _buildBody(context, viewModel)),
    );
  }

  bool _canChallenge(ResultsViewModel viewModel) =>
      showChallenges &&
      onChallenge != null &&
      ChallengeBuilder.canChallenge(viewModel.match);

  /// B-15: what the player can say on Results: play again, challenge a
  /// friend or go home.
  List<VoiceCommand> _voiceCommands(
    BuildContext context,
    ResultsViewModel viewModel,
  ) {
    final ready = viewModel.loadState == ResultsLoadState.ready;
    return <VoiceCommand>[
      VoiceCommand(
        phrases: const <String>['play again'],
        action: () => context.go(RouteNames.gameSetup),
      ),
      VoiceCommand(
        phrases: const <String>['challenge a friend', 'challenge'],
        action: () {
          if (ready && _canChallenge(viewModel)) {
            onChallenge?.call(viewModel.match);
          }
        },
      ),
      VoiceCommand(
        phrases: const <String>['home'],
        action: () => context.go(RouteNames.home),
      ),
    ];
  }

  Widget _buildBody(BuildContext context, ResultsViewModel viewModel) {
    switch (viewModel.loadState) {
      case ResultsLoadState.loading:
        return const LoadingStateWidget(message: 'Loading results...');
      case ResultsLoadState.empty:
        return const EmptyStateWidget(message: 'This game could not be found.');
      case ResultsLoadState.error:
        return GameErrorView(
          message: viewModel.errorMessage ?? 'Something went wrong.',
          onRetry: viewModel.load,
        );
      case ResultsLoadState.ready:
        final sections = _Sections(
          viewModel: viewModel,
          onPlayAgain: () => context.go(RouteNames.gameSetup),
          onChallenge: () => onChallenge?.call(viewModel.match),
          onHome: () => context.go(RouteNames.home),
          // Only games one player finished alone can be sent (D-13).
          showChallenges: _canChallenge(viewModel),
        );
        final phone = sections.phone(context);
        return ResponsiveLayout(
          phone: phone,
          wide: WideOrFallback(wide: sections.wide(context), fallback: phone),
        );
    }
  }
}

class _Sections {
  const _Sections({
    required this.viewModel,
    required this.onPlayAgain,
    required this.onChallenge,
    required this.onHome,
    required this.showChallenges,
  });

  final ResultsViewModel viewModel;
  final VoidCallback onPlayAgain;
  final VoidCallback onChallenge;
  final VoidCallback onHome;
  final bool showChallenges;

  Widget _summary(BuildContext context) {
    final spacing = context.spacing;
    final selected = viewModel.selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ScoreSummary(summary: selected, headline: viewModel.headline),
        SizedBox(height: spacing.sm),
        BreakdownRow(summary: selected),
        if (viewModel.isPassAndPlay) ...<Widget>[
          SizedBox(height: spacing.md),
          PlayerSelector(
            players: viewModel.players,
            selectedId: selected.playerId,
            onSelected: viewModel.selectPlayer,
          ),
        ],
      ],
    );
  }

  Widget _actions() {
    return ResultsActions(
      onPlayAgain: onPlayAgain,
      onChallenge: onChallenge,
      onHome: onHome,
      showChallenge: showChallenges,
    );
  }

  Widget phone(BuildContext context) {
    final spacing = context.spacing;
    return ListView(
      padding: EdgeInsets.all(spacing.md),
      children: <Widget>[
        _summary(context),
        SizedBox(height: spacing.md),
        _actions(),
        SizedBox(height: spacing.lg),
        ReviewList(answers: viewModel.review),
      ],
    );
  }

  Widget wide(BuildContext context) {
    final spacing = context.spacing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(spacing.md),
            children: <Widget>[
              _summary(context),
              SizedBox(height: spacing.md),
              _actions(),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(spacing.md),
            children: <Widget>[ReviewList(answers: viewModel.review)],
          ),
        ),
      ],
    );
  }
}
