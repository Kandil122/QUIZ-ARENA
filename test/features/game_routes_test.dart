import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/game_routes.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/game_shared/results_link.dart';

void main() {
  testWidgets('the setup route reads its query parameters', (tester) async {
    await _pumpGameRoute(
      tester,
      RouteNames.gameSetupPath(
        category: '22',
        difficulty: 'hard',
        mode: 'passAndPlay',
      ),
    );

    expect(find.text('Game setup'), findsOneWidget);
    expect(find.text('Geography'), findsOneWidget);
    expect(find.text('Player 1 name'), findsOneWidget);
    final hard = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Hard'),
    );
    expect(hard.selected, isTrue);
  });

  testWidgets('the question route loads questions from the repository', (
    tester,
  ) async {
    await _pumpGameRoute(tester, RouteNames.question);

    expect(find.textContaining('Question 1 of'), findsOneWidget);
    expect(find.text('50/50'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('the results route shows the match from its query', (
    tester,
  ) async {
    await _pumpGameRoute(tester, resultsLocation('fake-match-4'));

    expect(find.text('Results'), findsOneWidget);
    expect(find.text('3 of 5 correct'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
  });

  testWidgets('finishing the questions opens the results', (tester) async {
    await _pumpGameRoute(tester, RouteNames.question);

    final firstAnswer = find.byKey(const ValueKey<String>('answer-option-0'));
    for (var i = 0; i < 20; i++) {
      await tester.ensureVisible(firstAnswer);
      await tester.tap(firstAnswer);
      await tester.pumpAndSettle();
      // Give the save of the finished game time to end.
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('See results').evaluate().isNotEmpty) break;
      if (find.text('Next question').evaluate().isEmpty) {
        // Shows what is on the screen, to find out why it is stuck.
        final texts = tester.widgetList<Text>(find.byType(Text));
        debugPrint(texts.map((text) => text.data).join(' | '));
        break;
      }
      final next = find.text('Next question');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    final finish = find.text('See results');
    await tester.ensureVisible(finish);
    await tester.tap(finish);
    await tester.pumpAndSettle();

    expect(find.text('Results'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
  });
}

/// Opens the game routes on a phone-sized screen, on their own, so these
/// tests do not depend on how the Home screen lays itself out.
Future<void> _pumpGameRoute(WidgetTester tester, String location) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: location,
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
      providers: buildAppProviders(const AppDependencyConfig.allFakes()),
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}
