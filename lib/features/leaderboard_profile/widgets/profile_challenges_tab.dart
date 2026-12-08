import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../domain/models/challenge.dart';
import '../../../domain/models/game_result.dart';
import '../profile_view_model.dart';
import 'state_message.dart';

enum ChallengeBox { received, sent }

/// Friend challenges, split into received and sent. Playing a received
/// challenge is wired in D-13 (#61) through [onOpenChallenge].
///
/// [box] is held by the profile screen, so the choice survives rotation.
class ProfileChallengesTab extends StatelessWidget {
  const ProfileChallengesTab({
    required this.viewModel,
    required this.box,
    required this.onBoxChanged,
    this.onOpenChallenge,
    super.key,
  });

  final ProfileViewModel viewModel;
  final ChallengeBox box;
  final ValueChanged<ChallengeBox> onBoxChanged;
  final ValueChanged<Challenge>? onOpenChallenge;

  @override
  Widget build(BuildContext context) {
    if (!viewModel.hasAccount) {
      return const StateMessage(
        key: Key('profile-challenges-guest'),
        icon: Icons.sports_kabaddi_outlined,
        message:
            'Challenges need an account. Create one to challenge your '
            'friends by nickname.',
      );
    }

    final spacing = Theme.of(context).extension<AppSpacing>()!;
    final incoming = viewModel.incoming.value ?? const <Challenge>[];
    final waiting = incoming.where((c) => !c.isCompleted).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.fromLTRB(spacing.md, spacing.md, spacing.md, 0),
          child: SegmentedButton<ChallengeBox>(
            key: const Key('profile-challenge-box'),
            segments: <ButtonSegment<ChallengeBox>>[
              ButtonSegment<ChallengeBox>(
                value: ChallengeBox.received,
                icon: const Icon(Icons.call_received),
                label: Text(waiting == 0 ? 'Received' : 'Received ($waiting)'),
              ),
              const ButtonSegment<ChallengeBox>(
                value: ChallengeBox.sent,
                icon: Icon(Icons.call_made),
                label: Text('Sent'),
              ),
            ],
            selected: <ChallengeBox>{box},
            onSelectionChanged: (selection) => onBoxChanged(selection.first),
          ),
        ),
        Expanded(child: _list(context)),
      ],
    );
  }

  Widget _list(BuildContext context) {
    final received = box == ChallengeBox.received;
    final state = received ? viewModel.incoming : viewModel.sent;
    if (state.loading) {
      return const LoadingStateWidget(message: 'Loading challenges');
    }
    if (state.errorMessage != null) {
      return ErrorStateWidget(
        message: state.errorMessage!,
        onRetry: viewModel.listenChallenges,
      );
    }
    final list = state.value!;
    if (list.isEmpty) {
      return StateMessage(
        key: Key('profile-challenges-empty-${box.name}'),
        icon: received ? Icons.inbox_outlined : Icons.outbox_outlined,
        message: received
            ? 'No challenges yet. When a friend challenges you, it shows up '
                  'here.'
            : 'You have not challenged anyone yet. Finish a game and send '
                  'it to a friend.',
      );
    }

    final spacing = Theme.of(context).extension<AppSpacing>()!;
    return ListView.separated(
      key: PageStorageKey<String>('profile-challenges-${box.name}'),
      padding: EdgeInsets.all(spacing.md),
      itemCount: list.length,
      separatorBuilder: (_, _) => SizedBox(height: spacing.sm),
      itemBuilder: (context, index) {
        final challenge = list[index];
        return _ChallengeCard(
          key: ValueKey<String>('profile-challenge-${challenge.challengeId}'),
          challenge: challenge,
          received: received,
          onTap: onOpenChallenge == null
              ? null
              : () => onOpenChallenge!(challenge),
        );
      },
    );
  }
}

enum _Outcome { yourTurn, waiting, won, lost, draw }

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.received,
    this.onTap,
    super.key,
  });

  final Challenge challenge;
  final bool received;
  final VoidCallback? onTap;

  static final DateFormat _date = DateFormat.MMMd();

  _Outcome get _outcome {
    if (!challenge.isCompleted) {
      return received ? _Outcome.yourTurn : _Outcome.waiting;
    }
    final mine = received ? challenge.toResult! : challenge.fromResult;
    final theirs = received ? challenge.fromResult : challenge.toResult!;
    final order = _compare(mine, theirs);
    return order > 0
        ? _Outcome.won
        : order < 0
        ? _Outcome.lost
        : _Outcome.draw;
  }

  /// Points, then correct answers, then the faster total time.
  static int _compare(GameResult a, GameResult b) {
    if (a.points != b.points) return a.points.compareTo(b.points);
    if (a.correct != b.correct) return a.correct.compareTo(b.correct);
    return b.timeTakenMs.compareTo(a.timeTakenMs);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final quiz = theme.extension<QuizColors>()!;
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;

    final opponent = received ? challenge.fromNickname : challenge.toNickname;
    final mine = received ? challenge.toResult : challenge.fromResult;
    final theirs = received ? challenge.fromResult : challenge.toResult;
    final outcome = _outcome;

    final (String label, IconData icon, Color fg, Color bg) = switch (outcome) {
      _Outcome.yourTurn => (
        'Your turn',
        Icons.play_arrow_rounded,
        colors.onPrimary,
        colors.primary,
      ),
      _Outcome.waiting => (
        'Waiting',
        Icons.hourglass_empty,
        colors.onSurfaceVariant,
        colors.surfaceContainerHighest,
      ),
      _Outcome.won => (
        'Won',
        Icons.check_circle,
        quiz.correct,
        quiz.correctSurface,
      ),
      _Outcome.lost => ('Lost', Icons.cancel, quiz.wrong, quiz.wrongSurface),
      _Outcome.draw => (
        'Draw',
        Icons.drag_handle,
        colors.onSecondaryContainer,
        colors.secondaryContainer,
      ),
    };

    final subtitle = <String>[
      ?challenge.categoryName,
      _date.format(challenge.createdAt.toLocal()),
    ].join(' · ');
    final score = switch (outcome) {
      _Outcome.yourTurn => 'Beat ${theirs!.points} pts',
      _Outcome.waiting => 'You: ${mine!.points} pts',
      _ => '${mine!.points} – ${theirs!.points}',
    };

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.md),
        side: BorderSide(
          color: outcome == _Outcome.yourTurn
              ? colors.primary
              : colors.outlineVariant,
          width: outcome == _Outcome.yourTurn ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(spacing.md),
          child: Row(
            children: <Widget>[
              CircleAvatar(
                backgroundColor: colors.surfaceContainerHighest,
                foregroundColor: colors.onSurfaceVariant,
                child: Text(opponent.characters.first.toUpperCase()),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      received ? 'From $opponent' : 'To $opponent',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: spacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(radii.sm),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.sm,
                        vertical: spacing.xs,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(icon, size: 16, color: fg),
                          SizedBox(width: spacing.xs),
                          Text(
                            label,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    score,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
