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
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_pending_score_queue.dart';
import 'package:quiz_arena/data/repositories/fake_trivia_repository.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/domain/models/player.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:quiz_arena/domain/repositories/pending_score_queue.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';
import 'package:quiz_arena/features/game_setup/game_setup_screen.dart';
import 'package:quiz_arena/features/game_setup/game_setup_view_model.dart';
import 'package:quiz_arena/features/home/home_screen.dart';
import 'package:quiz_arena/features/leaderboard_profile/leaderboard_view.dart';
import 'package:quiz_arena/features/leaderboard_profile/profile_view.dart';
import 'package:quiz_arena/features/leaderboard_profile/profile_view_model.dart';
import 'package:quiz_arena/features/question/daily_challenge_screen.dart';
import 'package:quiz_arena/features/question_packs/packs_screen.dart';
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
    expect(find.text('5-day streak'), findsOneWidget);
    expect(
      find.text('10 questions. Can you keep your streak going?'),
      findsOneWidget,
    );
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

  testWidgets('each game mode opens its matching flow', (tester) async {
    final settingsViewModel = _createSettingsViewModel();
    addTearDown(settingsViewModel.dispose);
    final router = _createRouter(settingsViewModel);
    addTearDown(router.dispose);

    await _pumpHome(tester, router);

    await tester.ensureVisible(find.text('Solo'));
    await tester.tap(find.text('Solo'));
    await tester.pumpAndSettle();
    var setup = Provider.of<GameSetupViewModel>(
      tester.element(find.byType(GameSetupScreen)),
      listen: false,
    );
    expect(setup.buildConfig().mode, GameMode.solo);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Pass and play'));
    await tester.tap(find.text('Pass and play'));
    await tester.pumpAndSettle();
    setup = Provider.of<GameSetupViewModel>(
      tester.element(find.byType(GameSetupScreen)),
      listen: false,
    );
    expect(setup.passAndPlay, isTrue);
    expect(setup.buildConfig().mode, GameMode.passAndPlay);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Challenge a friend'));
    await tester.tap(find.text('Challenge a friend'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileView), findsOneWidget);
    final profileTabs = tester.widget<TabBar>(find.byType(TabBar));
    expect(profileTabs.controller!.index, ProfileTab.challenges.index);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Custom pack'));
    await tester.tap(find.text('Custom pack'));
    await tester.pumpAndSettle();
    expect(find.byType(PacksScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  });

  testWidgets('shows Played today after the daily game is saved', (
    tester,
  ) async {
    final settingsViewModel = _createSettingsViewModel();
    addTearDown(settingsViewModel.dispose);
    final router = _createRouter(settingsViewModel);
    addTearDown(router.dispose);

    await _pumpHome(tester, router);
    final matches = Provider.of<MatchRepository>(
      tester.element(find.byType(HomeScreen)),
      listen: false,
    );

    await tester.tap(find.text('Play challenge'));
    await tester.pump();

    final now = DateTime.now();
    await matches.saveMatch(
      Match(
        id: 'a15-daily-match',
        playerId: fakeLocalPlayerId,
        mode: GameMode.daily,
        totalQuestions: 10,
        points: 0,
        correctCount: 0,
        startedAt: now,
        finishedAt: now,
      ),
      const [],
      players: <Player>[fakeLocalPlayer],
    );
    router.pop();
    await tester.pumpAndSettle();

    expect(find.text('Played today'), findsOneWidget);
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
  final auth = Provider.of<AuthRepository>(
    tester.element(find.byType(HomeScreen)),
    listen: false,
  );
  await auth.signInWithEmail(
    email: FakeAuthRepository.sampleEmail,
    password: FakeAuthRepository.samplePassword,
  );
  await tester.pumpAndSettle();
}

int _modeGridColumnCount(WidgetTester tester) {
  final grid = tester.widget<GridView>(find.byType(GridView));
  final delegate =
      grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
  return delegate.crossAxisCount;
}
