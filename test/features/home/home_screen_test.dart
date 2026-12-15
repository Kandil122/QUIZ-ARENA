import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/app_router.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/core/settings/settings_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_pending_score_queue.dart';
import 'package:quiz_arena/data/repositories/fake_trivia_repository.dart';
import 'package:quiz_arena/domain/repositories/pending_score_queue.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';
import 'package:quiz_arena/features/game_setup/game_setup_screen.dart';
import 'package:quiz_arena/features/home/home_screen.dart';
import 'package:quiz_arena/features/leaderboard_profile/leaderboard_view.dart';
import 'package:quiz_arena/features/leaderboard_profile/profile_view.dart';
import 'package:quiz_arena/features/question/daily_challenge_screen.dart';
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
    expect(find.byTooltip('1 score waiting to upload'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);
    expect(find.byTooltip('Profile'), findsOneWidget);

    final queue = Provider.of<PendingScoreQueue>(
      tester.element(find.byType(HomeScreen)),
      listen: false,
    ) as FakePendingScoreQueue;
    await queue.markUploaded('fake-score-2');
    await tester.pump();
    expect(find.byTooltip('0 scores waiting to upload'), findsOneWidget);
  });

  testWidgets('header buttons open destinations with back navigation', (
    tester,
  ) async {
    final settingsViewModel = _createSettingsViewModel();
    addTearDown(settingsViewModel.dispose);
    final router = _createRouter(settingsViewModel);
    addTearDown(router.dispose);

    await _pumpHome(tester, router);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Choose a game mode'), findsOneWidget);

    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileView), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Choose a game mode'), findsOneWidget);
  });

  testWidgets('each game mode opens setup with its matching mode', (
    tester,
  ) async {
    final settingsViewModel = _createSettingsViewModel();
    addTearDown(settingsViewModel.dispose);
    final router = _createRouter(settingsViewModel);
    addTearDown(router.dispose);

    await _pumpHome(tester, router);

    const modes = <String>[
      'Solo',
      'Pass and play',
      'Challenge a friend',
      'Custom pack',
    ];

    for (final mode in modes) {
      final tile = find.text(mode);
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.byType(GameSetupScreen), findsOneWidget);

      expect(find.byType(BackButton), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Choose a game mode'), findsOneWidget);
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
    expect(find.byType(DailyChallengeScreen), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Choose a game mode'), findsOneWidget);

    final links = <String, Finder>{
      'Game setup': find.byType(GameSetupScreen),
      'Question packs': find.text('Quick Maths'),
      'Leaderboard': find.byType(LeaderboardView),
      'Profile': find.byType(ProfileView),
    };

    for (final entry in links.entries) {
      final link = find.text(entry.key);
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(entry.value, findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Choose a game mode'), findsOneWidget);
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

SettingsViewModel _createSettingsViewModel() =>
    SettingsViewModel(repository: InMemorySettingsRepository());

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
    MultiProvider(
      providers: <SingleChildWidget>[
        ...buildAppProviders(const AppDependencyConfig.allFakes()),
        Provider<TriviaRepository>.value(
          value: FakeTriviaRepository(random: Random(1)),
        ),
      ],
      child: MaterialApp.router(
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
