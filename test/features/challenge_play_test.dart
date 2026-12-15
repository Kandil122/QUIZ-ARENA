import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/game_routes.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/domain/repositories/challenge_repository.dart';
import 'package:quiz_arena/features/question/challenge_play_screen.dart';

/// B-14 (#31): playing a challenge that a friend sent.
///
/// The fake data has these challenges for the signed-in player:
/// * sample-challenge-1: sent to me, not played yet.
/// * sample-challenge-2: sent to me, already played.
/// * sample-challenge-3: sent by me.
void main() {
  late GoRouter router;

  Future<BuildContext> openChallenge(
    WidgetTester tester,
    String challengeId,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    router = GoRouter(
      initialLocation: RouteNames.home,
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
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The fake sample account is signed out at the start, so sign in.
    final context = tester.element(find.byType(MaterialApp).first);
    await context.read<AuthRepository>().signInWithEmail(
      email: FakeAuthRepository.sampleEmail,
      password: FakeAuthRepository.samplePassword,
    );
    router.go(RouteNames.challengePath(challengeId));
    await tester.pumpAndSettle();
    return context;
  }

  testWidgets('plays the questions of the challenge', (tester) async {
    await openChallenge(tester, 'sample-challenge-1');

    expect(find.text('What is the capital of Egypt?'), findsOneWidget);
    expect(find.text('Cairo'), findsOneWidget);

    // Close the screen, so the game timer stops.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a challenge that was already played is blocked', (tester) async {
    await openChallenge(tester, 'sample-challenge-2');

    expect(find.byKey(const Key('challenge-play-error')), findsOneWidget);
    expect(
      find.text('You have already played this challenge.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a challenge sent by me cannot be played by me', (tester) async {
    await openChallenge(tester, 'sample-challenge-3');

    expect(find.text('This challenge was not sent to you.'), findsOneWidget);
  });

  testWidgets('a missing challenge shows a message', (tester) async {
    await openChallenge(tester, 'no-such-challenge');

    expect(find.text('This challenge no longer exists.'), findsOneWidget);
  });

  testWidgets('the finished game is sent to the challenge', (tester) async {
    final context = await openChallenge(tester, 'sample-challenge-1');
    final challenges = context.read<ChallengeRepository>();

    // Answer every question with the first option.
    final firstAnswer = find.byKey(const ValueKey<String>('answer-option-0'));
    for (var i = 0; i < 10; i++) {
      await tester.ensureVisible(firstAnswer);
      await tester.tap(firstAnswer);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('See results').evaluate().isNotEmpty) break;
      final next = find.text('Next question');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
    }

    final saved = await challenges.getChallenge('sample-challenge-1');
    expect(saved!.isCompleted, isTrue);
    expect(saved.toResult!.total, 5);

    await tester.pumpWidget(const SizedBox());
  });

  test('the offline message is the one from the issue', () {
    expect(
      challengeOfflineMessage,
      "Your result will upload when you're back online.",
    );
  });
}
