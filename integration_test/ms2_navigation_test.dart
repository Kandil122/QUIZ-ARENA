import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/app.dart';
import 'package:quiz_arena/app/di/provider_bindings.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/core/connectivity/connectivity_service.dart';
import 'package:quiz_arena/core/settings/settings_repository.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:quiz_arena/domain/repositories/pending_score_queue.dart';
import 'package:quiz_arena/features/game_setup/game_setup_screen.dart';
import 'package:quiz_arena/features/game_setup/game_setup_view_model.dart';
import 'package:quiz_arena/features/leaderboard_profile/profile_view_model.dart';
import 'package:quiz_arena/features/question/game_view_model.dart';
import 'package:quiz_arena/features/question/question_screen.dart';
import 'package:quiz_arena/features/question_packs/packs_screen.dart';
import 'package:quiz_arena/features/results/results_screen.dart';
import 'package:quiz_arena/features/splash_auth/auth_view.dart';
import 'package:quiz_arena/firebase_options.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const host = '10.0.2.2';
  const password = 'secret1';

  setUpAll(() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  });

  tearDown(() => FirebaseAuth.instance.signOut());

  testWidgets('real-provider app navigates through MS2 screens and a game', (
    tester,
  ) async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final email = 'ms2-$stamp@example.com';
    final nickname = 'Nav${stamp % 1000000}';

    await tester.pumpWidget(
      QuizArenaApp(
        settingsRepository: InMemorySettingsRepository(),
        dependencyConfig: AppDependencyConfig(
          useCoreFakes: false,
          useGameFakes: false,
          useDataFakes: false,
          useSocialFakes: false,
          coreBindings: ProviderBindings(
            fakes: const [],
            real: [
              Provider<ConnectivityService>.value(
                value: ConnectivityService.withStreams(
                  initialStatus: () async => false,
                  statusChanges: () => const Stream<bool>.empty(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await _waitFor(tester, find.byType(AuthView));

    await _tap(tester, 'auth-switch-mode');
    await _enter(tester, 'auth-nickname', nickname);
    await _enter(tester, 'auth-email', email);
    await _enter(tester, 'auth-password', password);
    await _enter(tester, 'auth-confirm-password', password);
    await _tap(tester, 'auth-submit');
    await _waitFor(tester, find.text('Choose a game mode'));
    await _waitFor(tester, find.text('0-day streak'));
    await _waitFor(
      tester,
      find.text('10 questions. Can you keep your streak going?'),
    );

    await _tapText(tester, 'Question packs');
    await _waitFor(tester, find.byType(PacksScreen));
    await tester.pageBack();
    await _waitFor(tester, find.text('Choose a game mode'));

    await _tapText(tester, 'Challenge a friend');
    await _waitFor(tester, find.byKey(const Key('profile-tab-challenges')));
    final challengeTab = tester.widget<TabBar>(find.byType(TabBar));
    expect(challengeTab.controller!.index, ProfileTab.challenges.index);
    await tester.pageBack();
    await _waitFor(tester, find.text('Choose a game mode'));

    await _tapText(tester, 'Leaderboard');
    await _waitFor(tester, find.text('Leaderboards'));
    await tester.pageBack();
    await _waitFor(tester, find.text('Choose a game mode'));

    await tester.tap(find.byTooltip('Profile'));
    await _waitFor(tester, find.text(nickname));
    await tester.pageBack();
    await _waitFor(tester, find.text('Choose a game mode'));

    await tester.tap(find.byTooltip('Settings'));
    await _waitFor(tester, find.text('Settings'));
    await tester.pageBack();
    await _waitFor(tester, find.text('Choose a game mode'));

    await _tapText(tester, 'Play challenge');
    await _waitFor(tester, find.byType(QuestionScreen));
    await tester.pageBack();
    await _waitFor(tester, find.text('Choose a game mode'));

    await _tapText(tester, 'Solo');
    await _waitFor(tester, find.byType(GameSetupScreen));
    const questionCount = 5;
    Provider.of<GameSetupViewModel>(
      tester.element(find.byType(GameSetupScreen)),
      listen: false,
    ).setAmount(questionCount);
    await _tapText(tester, 'Start game');
    await _waitFor(tester, find.byType(QuestionScreen));

    final game = Provider.of<GameViewModel>(
      tester.element(find.byType(QuestionScreen)),
      listen: false,
    );
    expect(game.loadState, GameLoadState.ready);
    for (var index = 0; index < questionCount; index++) {
      final answer = find.byKey(
        ValueKey<String>('answer-option-${game.current.correctIndex}'),
      );
      await tester.ensureVisible(answer);
      await tester.tap(answer);
      await tester.pumpAndSettle();
      if (index < questionCount - 1) {
        await _tapText(tester, 'Next question');
      }
    }

    await _waitFor(tester, find.text('See results'));
    await _tapText(tester, 'See results');
    await _waitFor(tester, find.text('Results'));
    expect(find.text('Play again'), findsOneWidget);

    final resultsContext = tester.element(find.byType(ResultsScreen));
    final history = await Provider.of<MatchRepository>(
      resultsContext,
      listen: false,
    ).getHistory(FirebaseAuth.instance.currentUser!.uid);
    final pending = await Provider.of<PendingScoreQueue>(
      resultsContext,
      listen: false,
    ).pending();
    expect(history, hasLength(1));
    expect(pending, hasLength(1));
    expect(pending.single.matchId, game.resultsMatchId);

    await _tapText(tester, 'Home');
    await _waitFor(tester, find.text('1-day streak'));
  });
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 60));
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) fail('Not found: $finder');
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await _waitFor(tester, finder);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final finder = find.byKey(Key(key));
  await _waitFor(tester, finder);
  await tester.ensureVisible(finder);
  await tester.enterText(finder, text);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).first;
  await _waitFor(tester, finder);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
