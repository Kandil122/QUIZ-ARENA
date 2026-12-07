import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/app_router.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/game_shared/results_link.dart';

void main() {
  testWidgets('the setup route reads its query parameters', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = createAppRouter(onToggleTheme: (_) {});
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: buildAppProviders(const AppDependencyConfig.allFakes()),
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );

    router.go(
      RouteNames.gameSetupPath(
        category: '22',
        difficulty: 'hard',
        mode: 'passAndPlay',
      ),
    );
    await tester.pumpAndSettle();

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
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = createAppRouter(onToggleTheme: (_) {});
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: buildAppProviders(const AppDependencyConfig.allFakes()),
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );

    router.go(RouteNames.question);
    await tester.pumpAndSettle();

    expect(find.textContaining('Question 1 of'), findsOneWidget);
    expect(find.text('50/50'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('the results route shows the match from its query', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = createAppRouter(onToggleTheme: (_) {});
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: buildAppProviders(const AppDependencyConfig.allFakes()),
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );

    router.go(resultsLocation('fake-match-4'));
    await tester.pumpAndSettle();

    expect(find.text('Results'), findsOneWidget);
    expect(find.text('3 of 5 correct'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
  });

  testWidgets('finishing the questions opens the results', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = createAppRouter(onToggleTheme: (_) {});
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: buildAppProviders(const AppDependencyConfig.allFakes()),
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    router.go(RouteNames.question);
    await tester.pumpAndSettle();

    for (var i = 0; i < 20; i++) {
      await tester.tap(find.byKey(const ValueKey<String>('answer-option-0')));
      await tester.pumpAndSettle();
      if (find.text('See results').evaluate().isNotEmpty) break;
      await tester.tap(find.text('Next question'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('See results'));
    await tester.pumpAndSettle();

    expect(find.text('Results'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
  });
}
