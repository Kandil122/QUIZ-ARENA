import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../domain/models/game_config.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/models/match.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/pack_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/trivia_repository.dart';
import '../../features/challenges/widgets/send_challenge_sheet.dart';
import '../../features/game_setup/game_setup_screen.dart';
import '../../features/game_setup/game_setup_view_model.dart';
import '../../features/game_shared/results_link.dart';
import '../../features/question/challenge_play_screen.dart';
import '../../features/question/daily_challenge_screen.dart';
import '../../features/question/game_view_model.dart';
import '../../features/question/question_screen.dart';
import '../../features/question/question_voice.dart';
import '../../features/results/results_screen.dart';
import '../../features/results/results_view_model.dart';
import '../../features/settings/settings_view_model.dart';
import '../../services/notifications/reminder_scheduler.dart';
import '../../services/voice/speech_service.dart';
import '../../services/voice/tts_service.dart';
import '../session/player_session.dart';
import 'route_names.dart';

/// Used when the Question route is opened without a config.
const GameConfig _defaultConfig = GameConfig(
  mode: GameMode.solo,
  amount: GameConfig.minAmount,
  playerNames: <String>['Player 1'],
);

/// Used as the owner of a game when nobody is signed in.
const String _localPlayerId = 'local-player';

List<GoRoute> gameRoutes({
  required ValueChanged<Brightness> onToggleTheme,
  SettingsViewModel? settingsViewModel,
}) => <GoRoute>[
  GoRoute(
    path: RouteNames.gameSetup,
    name: 'gameSetup',
    builder: (context, state) {
      final query = state.uri.queryParameters;
      final mode = query[RouteParamKeys.mode];
      return ChangeNotifierProvider<GameSetupViewModel>(
        create: (context) {
          final viewModel = GameSetupViewModel(
            repository: context.read<TriviaRepository>(),
            passAndPlay: mode == GameMode.passAndPlay.name,
            packId: query[RouteParamKeys.packId],
            initialCategoryId: int.tryParse(
              query[RouteParamKeys.category] ?? '',
            ),
            initialDifficulty: query[RouteParamKeys.difficulty],
          );
          viewModel.loadCategories();
          return viewModel;
        },
        child: GameSetupScreen(onToggleTheme: onToggleTheme),
      );
    },
  ),
  GoRoute(
    path: RouteNames.question,
    name: 'question',
    builder: (context, state) {
      final extra = state.extra;
      final config = extra is GameConfig ? extra : _defaultConfig;
      return MultiProvider(
        providers: <SingleChildWidget>[
          ChangeNotifierProvider<GameViewModel>(
            create: (context) {
              final session = context.read<PlayerSession>();
              final reminders = context.read<ReminderScheduler?>();
              final uid = session.user?.uid;
              final isGuest = !session.canCompete;
              final viewModel = GameViewModel(
                trivia: context.read<TriviaRepository>(),
                matches: context.read<MatchRepository>(),
                packs: context.read<PackRepository>(),
                profiles: context.read<ProfileRepository>(),
                config: config,
                ownerId: session.user?.uid ?? _localPlayerId,
                canCompete: session.canCompete,
                // D-15.3: streak and streak warning after every game.
                onSaved: (_) => unawaited(
                  reminders?.onMatchFinished(uid: uid, isGuest: isGuest),
                ),
              );
              viewModel.load();
              return viewModel;
            },
          ),
          // B-12 and B-13: reads the question and listens to the answer.
          ChangeNotifierProvider<QuestionVoice>(
            create: (context) => QuestionVoice(
              tts: context.read<TtsService>(),
              speech: context.read<SpeechService>(),
              game: context.read<GameViewModel>(),
              autoRead: settingsViewModel?.settings.voiceEnabled ?? false,
            ),
          ),
        ],
        child: Builder(
          builder: (context) => QuestionScreen(
            onToggleTheme: onToggleTheme,
            voice: context.read<QuestionVoice>(),
          ),
        ),
      );
    },
  ),
  GoRoute(
    path: RouteNames.results,
    name: 'results',
    builder: (context, state) {
      final matchId = state.uri.queryParameters[resultsMatchIdKey] ?? '';
      return ChangeNotifierProvider<ResultsViewModel>(
        key: ValueKey<String>('results-$matchId'),
        create: (context) {
          final viewModel = ResultsViewModel(
            repository: context.read<MatchRepository>(),
            matchId: matchId,
          );
          viewModel.load();
          return viewModel;
        },
        child: ResultsScreen(
          onToggleTheme: onToggleTheme,
          showChallenges: context.watch<PlayerSession>().canCompete,
          onChallenge: (match) => unawaited(_sendChallenge(context, match)),
        ),
      );
    },
  ),
  GoRoute(
    path: RouteNames.dailyChallenge,
    name: 'dailyChallenge',
    // C-16: today's shared question set, once per day.
    builder: (context, state) {
      final ownerId = context.read<PlayerSession>().user?.uid ?? _localPlayerId;
      return DailyChallengeScreen(
        key: ValueKey<String>('daily-challenge-$ownerId'),
        ownerId: ownerId,
        onToggleTheme: onToggleTheme,
        autoRead: settingsViewModel?.settings.voiceEnabled ?? false,
      );
    },
  ),
  GoRoute(
    path: RouteNames.challenge,
    name: 'challenge',
    builder: (context, state) {
      final challengeId =
          state.pathParameters[RouteParamKeys.challengeId] ?? '';
      return ChallengePlayScreen(
        key: ValueKey<String>('challenge-play-$challengeId'),
        challengeId: challengeId,
        onToggleTheme: onToggleTheme,
        autoRead: settingsViewModel?.settings.voiceEnabled ?? false,
      );
    },
  ),
];

/// D-13: picks a friend and sends them this game's questions.
Future<void> _sendChallenge(BuildContext context, Match match) async {
  final messenger = ScaffoldMessenger.of(context);
  final sent = await showSendChallengeSheet(context, matchId: match.id);
  if (sent == null) return;
  messenger.showSnackBar(
    SnackBar(content: Text('Challenge sent to ${sent.toNickname}.')),
  );
}
