import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../core/validation/profile_validators.dart';
import '../../../domain/models/challenge.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../../domain/repositories/challenge_repository.dart';
import '../../../domain/repositories/match_repository.dart';
import '../../../domain/repositories/profile_repository.dart';
import '../../../domain/repositories/question_cache_dao.dart';
import '../send_challenge_view_model.dart';

/// Opens the "Challenge a friend" sheet for the saved match [matchId].
/// Completes with the sent challenge, or null when the sheet was closed.
Future<Challenge?> showSendChallengeSheet(
  BuildContext context, {
  required String matchId,
}) {
  final uid = context.read<AuthRepository>().currentUser?.uid ?? '';
  return showModalBottomSheet<Challenge>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => ChangeNotifierProvider<SendChallengeViewModel>(
      create: (_) => SendChallengeViewModel(
        matchId: matchId,
        uid: uid,
        profiles: context.read<ProfileRepository>(),
        challenges: context.read<ChallengeRepository>(),
        matches: context.read<MatchRepository>(),
        categories: context.read<QuestionCacheDao?>(),
      ),
      child: const SendChallengeSheet(),
    ),
  );
}

/// Pick a friend by nickname and send them this game's questions.
class SendChallengeSheet extends StatelessWidget {
  const SendChallengeSheet({super.key});

  Future<void> _send(BuildContext context) async {
    final viewModel = context.read<SendChallengeViewModel>();
    final challenge = await viewModel.send();
    if (challenge != null && context.mounted) {
      Navigator.of(context).pop(challenge);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<SendChallengeViewModel>();
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;

    return Padding(
      padding: EdgeInsets.only(
        left: spacing.lg,
        right: spacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + spacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('Challenge a friend', style: theme.textTheme.titleLarge),
          SizedBox(height: spacing.xs),
          Text(
            'Your friend gets the same questions in the same order. The '
            'higher score wins.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: spacing.md),
          TextField(
            key: const Key('send-challenge-nickname'),
            controller: viewModel.nickname,
            autofocus: true,
            enabled: !viewModel.isSending,
            textInputAction: TextInputAction.send,
            autocorrect: false,
            maxLength: ProfileValidators.nicknameMaxLength,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9_]')),
            ],
            decoration: InputDecoration(
              labelText: "Friend's nickname",
              prefixIcon: const Icon(Icons.alternate_email),
              errorText: viewModel.errorMessage,
              errorMaxLines: 2,
            ),
            onSubmitted: (_) => _send(context),
          ),
          SizedBox(height: spacing.sm),
          FilledButton.icon(
            key: const Key('send-challenge-button'),
            onPressed: viewModel.isSending ? null : () => _send(context),
            icon: viewModel.isSending
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
            label: Text(viewModel.isSending ? 'Sending' : 'Send challenge'),
          ),
        ],
      ),
    );
  }
}
