import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/game_routes.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/app/session/player_session.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/domain/models/daily_challenge.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/domain/repositories/daily_challenge_repository.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:quiz_arena/features/question/daily_challenge_screen.dart';
import 'package:quiz_arena/features/question/question_screen.dart';

/// C-16 (#123): the daily challenge flow from the Home card, on the fakes.
void main() {
  late GoRouter router;

  Future<BuildContext> pumpApp(
    WidgetTester tester, {
    List<SingleChildWidget> overrides = const <SingleChildWidget>[],
  }) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    router = GoRouter(
      initialLocation: RouteNames.home,
      routes: <RouteBase>[
        ...gameRoutes(onToggleTheme: (_) {}),
        GoRoute(
          path: RouteNames.home,
          builder: (context, state) => const Text('Home'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: <SingleChildWidget>[
          ...buildAppProviders(const AppDependencyConfig.allFakes()),
          ...overrides,
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(MaterialApp).first);
    await context.read<AuthRepository>().signInWithEmail(
      email: FakeAuthRepository.sampleEmail,
      password: FakeAuthRepository.samplePassword,
    );
    await tester.pumpAndSettle();
    return context;
  }

  Future<void> openDaily(WidgetTester tester) async {
    router.go(RouteNames.dailyChallenge);
    await tester.pumpAndSettle();
  }

  /// Answers with the first option until the game is over.
  Future<void> playToTheEnd(WidgetTester tester) async {
    final firstAnswer = find.byKey(const ValueKey<String>('answer-option-0'));
    for (var i = 0; i < DailyChallenge.questionCount; i++) {
      await tester.ensureVisible(firstAnswer);
      await tester.tap(firstAnswer);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('See results').evaluate().isNotEmpty) return;
      final next = find.text('Next question');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('plays the stored set of the day', (tester) async {
    final context = await pumpApp(tester);
    final today = await context.read<DailyChallengeRepository>().getToday();

    await openDaily(tester);

    expect(find.byType(QuestionScreen), findsOneWidget);
    expect(find.text(today.questions.first.text), findsOneWidget);

    // Close the screen, so the game timer stops.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'a finished game is saved as daily and a second play is blocked',
    (tester) async {
      final context = await pumpApp(tester);
      await openDaily(tester);
      await playToTheEnd(tester);

      final matches = context.read<MatchRepository>();
      final uid = context.read<PlayerSession>().user!.uid;
      final history = await matches.getHistory(uid);
      final daily = history.where((m) => m.mode == GameMode.daily).toList();
      expect(daily, hasLength(1));
      expect(daily.single.totalQuestions, DailyChallenge.questionCount);

      router.go(RouteNames.home);
      await tester.pumpAndSettle();
      await openDaily(tester);

      expect(find.byKey(const Key('daily-challenge-played')), findsOneWidget);
      expect(find.text(dailyPlayedTitle), findsOneWidget);
      expect(find.text(dailyPlayedMessage), findsOneWidget);

      await tester.tap(find.text('Back to Home'));
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
    },
  );

  testWidgets('offline before the set was loaded shows a friendly message', (
    tester,
  ) async {
    await pumpApp(
      tester,
      overrides: <SingleChildWidget>[
        Provider<DailyChallengeRepository>(
          create: (_) => _OfflineDailyChallenge(),
        ),
      ],
    );
    await openDaily(tester);

    expect(find.byKey(const Key('daily-challenge-error')), findsOneWidget);
    expect(find.text(dailyOfflineMessage), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}

class _OfflineDailyChallenge implements DailyChallengeRepository {
  @override
  Future<DailyChallenge> getToday() async => throw const Network();

  @override
  Future<bool> hasPlayedToday(String playerId) async => false;
}
