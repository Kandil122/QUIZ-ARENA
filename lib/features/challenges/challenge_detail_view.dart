import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/theme_extensions.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../core/widgets/error_state_widget.dart';
import '../../core/widgets/loading_state_widget.dart';
import '../../domain/challenge_compare.dart';
import '../../domain/models/challenge.dart';
import '../../domain/models/game_result.dart';
import 'challenge_detail_view_model.dart';

/// Both results of one friend challenge, side by side, and who won.
/// Owner: Member D.
///
/// A received challenge that is still waiting shows the "Play challenge"
/// button, which opens B's challenge game (B-14 #31) through [onPlay].
class ChallengeDetailView extends StatelessWidget {
  const ChallengeDetailView({required this.viewModel, this.onPlay, super.key});

  final ChallengeDetailViewModel viewModel;
  final ValueChanged<Challenge>? onPlay;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Challenge')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) => switch (viewModel.state) {
            ChallengeDetailState.loading => const LoadingStateWidget(
              message: 'Loading challenge',
            ),
            ChallengeDetailState.empty => const EmptyStateWidget(
              message: 'This challenge no longer exists.',
            ),
            ChallengeDetailState.error => ErrorStateWidget(
              message: viewModel.errorMessage ?? 'Something went wrong.',
              onRetry: viewModel.load,
            ),
            ChallengeDetailState.ready => _body(context),
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final spacing = Theme.of(context).extension<AppSpacing>()!;
    final challenge = viewModel.challenge;
    return RefreshIndicator(
      onRefresh: viewModel.load,
      child: ListView(
        key: const Key('challenge-detail'),
        padding: EdgeInsets.all(spacing.md),
        children: <Widget>[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _OutcomeBanner(viewModel: viewModel),
                  SizedBox(height: spacing.md),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Expanded(
                          child: _ResultCard(
                            key: const Key('challenge-result-me'),
                            title: 'You',
                            result: viewModel.myResult,
                            highlight:
                                viewModel.comparison?.outcome ==
                                ChallengeOutcome.win,
                          ),
                        ),
                        SizedBox(width: spacing.sm),
                        Expanded(
                          child: _ResultCard(
                            key: const Key('challenge-result-opponent'),
                            title: viewModel.opponentNickname,
                            result: viewModel.opponentResult,
                            highlight:
                                viewModel.comparison?.outcome ==
                                ChallengeOutcome.loss,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: spacing.md),
                  _InfoCard(challenge: challenge),
                  if (viewModel.canPlay && onPlay != null) ...<Widget>[
                    SizedBox(height: spacing.lg),
                    FilledButton.icon(
                      key: const Key('challenge-play'),
                      onPressed: () => onPlay!(challenge),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Play challenge'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OutcomeBanner extends StatelessWidget {
  const _OutcomeBanner({required this.viewModel});

  final ChallengeDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final quiz = theme.extension<QuizColors>()!;
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;
    final opponent = viewModel.opponentNickname;
    final comparison = viewModel.comparison;

    final (
      String title,
      String subtitle,
      IconData icon,
      Color fg,
      Color bg,
    ) = switch (comparison?.outcome) {
      null when viewModel.isReceived => (
        'Your turn',
        '$opponent challenged you. Beat '
            '${viewModel.opponentResult!.points} points to win.',
        Icons.sports_kabaddi_outlined,
        colors.onPrimaryContainer,
        colors.primaryContainer,
      ),
      null => (
        'Waiting for $opponent',
        'You will see who won once $opponent plays.',
        Icons.hourglass_empty,
        colors.onSurfaceVariant,
        colors.surfaceContainerHighest,
      ),
      ChallengeOutcome.win => (
        'You won!',
        _reason(comparison!.decidedBy, won: true),
        Icons.emoji_events,
        quiz.correct,
        quiz.correctSurface,
      ),
      ChallengeOutcome.loss => (
        '$opponent won',
        _reason(comparison!.decidedBy, won: false),
        Icons.sentiment_dissatisfied_outlined,
        quiz.wrong,
        quiz.wrongSurface,
      ),
      ChallengeOutcome.tie => (
        "It's a draw",
        _reason(DecidedBy.tie, won: false),
        Icons.drag_handle,
        colors.onSecondaryContainer,
        colors.secondaryContainer,
      ),
    };

    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        key: const Key('challenge-outcome'),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(radii.md),
        ),
        child: Padding(
          padding: EdgeInsets.all(spacing.md),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 40, color: fg),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(color: fg),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _reason(DecidedBy decidedBy, {required bool won}) =>
      switch (decidedBy) {
        DecidedBy.points => won ? 'You scored more points.' : 'More points.',
        DecidedBy.correct =>
          'Same points, decided by ${won ? 'your ' : ''}more correct answers.',
        DecidedBy.time =>
          'Same points and correct answers, decided by the faster time.',
        DecidedBy.tie => 'Same points, correct answers and time.',
      };
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.title,
    required this.result,
    required this.highlight,
    super.key,
  });

  final String title;
  final GameResult? result;
  final bool highlight;

  static final NumberFormat _seconds = NumberFormat('0.0');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;
    final played = result;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(radii.md),
        border: Border.all(
          color: highlight ? colors.primary : colors.outlineVariant,
          width: highlight ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                if (highlight)
                  Icon(Icons.emoji_events, size: 20, color: colors.primary),
              ],
            ),
            SizedBox(height: spacing.sm),
            if (played == null)
              Text(
                'Not played yet',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              )
            else ...<Widget>[
              Text(
                '${played.points}',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'points',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              SizedBox(height: spacing.sm),
              _line(
                context,
                Icons.check_circle_outline,
                '${played.correct} '
                'of ${played.total} correct',
              ),
              SizedBox(height: spacing.xs),
              _line(
                context,
                Icons.timer_outlined,
                '${_seconds.format(played.timeTakenMs / 1000)} s',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _line(BuildContext context, IconData icon, String text) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: colors.onSurfaceVariant),
        SizedBox(width: theme.extension<AppSpacing>()!.xs),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.challenge});

  final Challenge challenge;

  static final DateFormat _date = DateFormat.yMMMd();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>()!;
    final difficulty = challenge.difficulty;
    final details = <String>[
      challenge.categoryName ?? 'Any category',
      if (difficulty != null && difficulty.isNotEmpty)
        difficulty[0].toUpperCase() + difficulty.substring(1),
      '${challenge.questions.length} questions',
    ].join(' · ');

    return ListTile(
      contentPadding: EdgeInsets.symmetric(horizontal: spacing.xs),
      leading: Icon(Icons.quiz_outlined, color: colors.primary),
      title: Text(details),
      subtitle: Text(
        '${challenge.fromNickname} challenged ${challenge.toNickname} on '
        '${_date.format(challenge.createdAt.toLocal())}',
      ),
    );
  }
}
