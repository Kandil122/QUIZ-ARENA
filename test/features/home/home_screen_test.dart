import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:quiz_arena/app/router/app_router.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/core/settings/settings_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/features/settings/settings_view_model.dart';

void main() {
  testWidgets('shows the daily challenge, streak, modes and shortcuts', (
    tester,
  ) async {
    final settingsViewModel = _createSettingsViewModel();
    addTearDown(settingsViewModel.dispose);
    final router = _createRouter(settingsViewModel);
    addTearDown(router.dispose);

    await _pumpHome(tester, router);

    expect(find.text('Daily challenge'), findsOneWidget);
    expect(find.text('4-day streak'), findsOneWidget);
    expect(find.text('Choose a game mode'), findsOneWidget);
    expect(find.text('Solo'), findsOneWidget);
    expect(find.text('Pass and play'), findsOneWidget);
    expect(find.text('Challenge a friend'), findsOneWidget);
    expect(find.text('Custom pack'), findsOneWidget);
    expect(find.text('Game setup'), findsOneWidget);
    expect(find.text('Question packs'), findsOneWidget);
    expect(find.text('Leaderboard'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('each game mode opens setup with its matching mode', (
    tester,
  ) async {
    final settingsViewModel = _createSettingsViewModel();
    addTearDown(settingsViewModel.dispose);
    final router = _createRouter(settingsViewModel);
    addTearDown(router.dispose);

    await _pumpHome(tester, router);

    const modes = <String, GameMode>{
      'Solo': GameMode.solo,
      'Pass and play': GameMode.passAndPlay,
      'Challenge a friend': GameMode.challenge,
      'Custom pack': GameMode.pack,
    };

    for (final entry in modes.entries) {
      final tile = find.text(entry.key);
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      final uri = router.routeInformationProvider.value.uri;
      expect(uri.path, RouteNames.gameSetup);
      expect(uri.queryParameters[RouteParamKeys.mode], entry.value.name);

      router.go(RouteNames.home);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('daily challenge and shortcuts navigate to their destinations', (
    tester,
  ) async {
    final settingsViewModel = _createSettingsViewModel();
    addTearDown(settingsViewModel.dispose);
    final router = _createRouter(settingsViewModel);
    addTearDown(router.dispose);

    await _pumpHome(tester, router);

    await tester.tap(find.text('Play challenge'));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      RouteNames.dailyChallenge,
    );

    final links = <String, String>{
      'Game setup': RouteNames.gameSetup,
      'Question packs': RouteNames.packs,
      'Leaderboard': RouteNames.leaderboard,
      'Profile': RouteNames.profile,
    };

    for (final entry in links.entries) {
      router.go(RouteNames.home);
      await tester.pumpAndSettle();

      final link = find.text(entry.key);
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, entry.value);
    }
  });

  testWidgets('adapts the mode grid to width and supports both themes', (
    tester,
  ) async {
    final settingsViewModel = _createSettingsViewModel();
    addTearDown(settingsViewModel.dispose);
    final router = _createRouter(settingsViewModel);
    addTearDown(router.dispose);

    await _pumpHome(
      tester,
      router,
      size: const Size(400, 800),
      theme: AppTheme.light(),
    );
    expect(_modeGridColumnCount(tester), 1);
    expect(
      Theme.of(tester.element(find.text('Quiz Arena'))).brightness,
      Brightness.light,
    );

    await _pumpHome(
      tester,
      router,
      size: const Size(900, 600),
      theme: AppTheme.dark(),
    );
    expect(_modeGridColumnCount(tester), 2);
    expect(
      Theme.of(tester.element(find.text('Quiz Arena'))).brightness,
      Brightness.dark,
    );
  });
}

SettingsViewModel _createSettingsViewModel() => SettingsViewModel(
  repository: InMemorySettingsRepository(),
);

GoRouter _createRouter(SettingsViewModel settingsViewModel) => createAppRouter(
  onToggleTheme: (_) {},
  settingsViewModel: settingsViewModel,
);

Future<void> _pumpHome(
  WidgetTester tester,
  GoRouter router, {
  Size size = const Size(400, 800),
  ThemeData? theme,
}) async {
  final selectedTheme = theme ?? AppTheme.light();
  await tester.pumpWidget(
    MaterialApp.router(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: selectedTheme.brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQueryData(size: size),
        child: child!,
      ),
    ),
  );
  router.go(RouteNames.home);
  await tester.pumpAndSettle();
}

int _modeGridColumnCount(WidgetTester tester) {
  final grid = tester.widget<GridView>(find.byType(GridView));
  final delegate =
      grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
  return delegate.crossAxisCount;
}
