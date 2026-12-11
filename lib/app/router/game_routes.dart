import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../domain/models/game_config.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/trivia_repository.dart';
import '../../features/game_setup/game_setup_screen.dart';
import '../../features/game_setup/game_setup_view_model.dart';
import '../../features/game_shared/results_link.dart';
import '../../features/question/question_screen.dart';
import '../../features/question/question_view_model.dart';
import '../../features/results/results_screen.dart';
import '../../features/results/results_view_model.dart';
import '../session/player_session.dart';
import 'core_routes.dart';
import 'route_names.dart';

/// Used when the Question route is opened without a config.
const GameConfig _defaultConfig = GameConfig(
  mode: GameMode.solo,
  amount: GameConfig.minAmount,
  playerNames: <String>['Player 1'],
);

List<GoRoute> gameRoutes({
  required ValueChanged<Brightness> onToggleTheme,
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
      return ChangeNotifierProvider<QuestionViewModel>(
        create: (context) {
          final viewModel = QuestionViewModel(
            repository: context.read<TriviaRepository>(),
            config: config,
          );
          viewModel.load();
          return viewModel;
        },
        child: QuestionScreen(onToggleTheme: onToggleTheme),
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
          showChallenges: !context.watch<PlayerSession>().isGuest,
        ),
      );
    },
  ),
  GoRoute(
    path: RouteNames.dailyChallenge,
    name: 'dailyChallenge',
    builder: (context, state) => PlaceholderScreen(
      title: 'Daily challenge',
      onToggleTheme: onToggleTheme,
    ),
  ),
  GoRoute(
    path: RouteNames.challenge,
    name: 'challenge',
    builder: (context, state) => PlaceholderScreen(
      title:
          'Challenge ${state.pathParameters[RouteParamKeys.challengeId] ?? ''}',
      onToggleTheme: onToggleTheme,
    ),
  ),
];
