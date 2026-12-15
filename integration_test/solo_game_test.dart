import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/game_routes.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/app/session/player_session.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/data/repositories/fake_trivia_repository.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:quiz_arena/domain/repositories/pending_score_queue.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';
import 'package:quiz_arena/features/results/results_screen.dart';

/// B-16 (#33): a solo game from the start to the history.
///
/// The player starts a solo game on Game Setup and answers every question.
/// Then the Results screen must open, the match must be in the history,
/// and exactly one new score must wait in the pending queue.
///
/// Nothing leaves the device: the questions come from the fake trivia
/// repository (the mocked API) and the player, the history and the queue
/// are the fakes of the app. No internet is needed, so the auto-test
/// script can run it as it is:
///
/// ```
/// flutter test integration_test/solo_game_test.dart -d emulator-5554
/// ```
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a solo game ends in Results, the history and the queue', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: RouteNames.gameSetup,
      routes: <RouteBase>[
        ...gameRoutes(onToggleTheme: (_) {}),
        GoRoute(
          path: RouteNames.home,
          builder: (context, state) => const SizedBox.shrink(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: <SingleChildWidget>[
          ...buildAppProviders(const AppDependencyConfig.allFakes()),
          // The mocked API: fixed questions, no internet.
          Provider<TriviaRepository>.value(
            value: FakeTriviaRepository(random: Random(1)),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The fake sample account starts signed out, so sign in first.
    // Only a registered player gets a pending score.
    final setupContext = tester.element(find.text('Game setup'));
    await setupContext.read<AuthRepository>().signInWithEmail(
      email: FakeAuthRepository.sampleEmail,
      password: FakeAuthRepository.samplePassword,
    );
    await tester.pumpAndSettle();

    // What the app has before the game.
    final queue = setupContext.read<PendingScoreQueue>();
    final matches = setupContext.read<MatchRepository>();
    final playerId = setupContext.read<PlayerSession>().user!.uid;
    final queuedBefore = await queue.pending();
    final scoreIdsBefore = <String>{
      for (final score in queuedBefore) score.scoreId,
    };

    // 1. Start a solo game.
    await tester.tap(find.text('Start game'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Question 1 of'), findsOneWidget);

    // 2. Answer every question with the first option.
    final firstAnswer = find.byKey(const ValueKey<String>('answer-option-0'));
    for (var i = 0; i < 60; i++) {
      await tester.ensureVisible(firstAnswer);
      await tester.tap(firstAnswer);
      await tester.pumpAndSettle();
      // Give the save of the finished game time to end.
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('See results').evaluate().isNotEmpty) break;
      final next = find.text('Next question');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
    }

    // 3. Results are shown.
    final seeResults = find.text('See results');
    await tester.ensureVisible(seeResults);
    await tester.tap(seeResults);
    await tester.pumpAndSettle();
    expect(find.byType(ResultsScreen), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);

    // 4. One new pending score was queued.
    final queuedAfter = await queue.pending();
    final newScores = <String>[];
    for (final score in queuedAfter) {
      final matchId = score.matchId;
      if (!scoreIdsBefore.contains(score.scoreId) && matchId != null) {
        newScores.add(matchId);
      }
    }
    expect(newScores, hasLength(1));

    // 5. The match of that score is in the history.
    final history = await matches.getHistory(playerId);
    final historyIds = <String>[for (final match in history) match.id];
    expect(historyIds, contains(newScores.single));
  });
}
