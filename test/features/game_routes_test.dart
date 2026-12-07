import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/app_router.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';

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
}
