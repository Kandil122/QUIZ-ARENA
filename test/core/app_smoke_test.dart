import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:quiz_arena/app/app.dart';
import 'package:quiz_arena/app/di/provider_bindings.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/app_router.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/core/settings/settings_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/theme/theme_extensions.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/features/leaderboard_profile/leaderboard_view.dart';
import 'package:quiz_arena/features/leaderboard_profile/profile_view.dart';
import 'package:quiz_arena/features/question/challenge_play_screen.dart';
import 'package:quiz_arena/features/question/daily_challenge_screen.dart';
import 'package:quiz_arena/features/settings/settings_view_model.dart';
import 'package:quiz_arena/features/splash_auth/auth_view.dart';
import 'package:quiz_arena/features/splash_auth/splash_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('app opens with the splash, then sign-in, then home', (
    tester,
  ) async {
    await tester.pumpWidget(
      QuizArenaApp(settingsRepository: InMemorySettingsRepository()),
    );

    expect(find.byType(SplashView), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(AuthView), findsOneWidget);

    await _continueAsGuest(tester);
    expect(find.text('Choose a game mode'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);
    expect(find.byTooltip('Profile'), findsOneWidget);
    final appContext = tester.element(find.byType(Scaffold));
    expect(
      Provider.of<AppDependencyConfig>(appContext, listen: false).useFakes,
      isTrue,
    );
  });

  testWidgets('home settings switch the app to dark mode', (tester) async {
    await tester.pumpWidget(
      QuizArenaApp(
        settingsRepository: InMemorySettingsRepository(
          initialSettings: const AppSettings(themeMode: ThemeMode.light),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _continueAsGuest(tester);

    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.light,
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('app restores the saved theme mode on startup', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings.themeMode': 'dark',
    });
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      QuizArenaApp(
        settingsRepository: SharedPreferencesSettingsRepository(preferences),
      ),
    );

    final appContext = tester.element(find.byType(Scaffold));
    expect(Theme.of(appContext).brightness, Brightness.dark);
  });

  test('theme exposes spacing, radii and quiz-colour extensions', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();

    expect(light.extension<AppSpacing>()?.md, 16);
    expect(light.extension<AppRadii>()?.xl, 28);
    expect(light.extension<QuizColors>()?.correct, const Color(0xFF2E7D32));
    expect(dark.extension<QuizColors>()?.correct, const Color(0xFFA5D6A7));
  });

  test('light and dark themes use readable primary text', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();

    expect(light.colorScheme.onSurface, const Color(0xFF1E293B));
    expect(dark.colorScheme.onSurface, const Color(0xFFF8FAFC));
  });

  test('route names cover the app feature destinations', () {
    expect(RouteNames.root, '/');
    expect(RouteNames.auth, '/auth');
    expect(RouteNames.home, '/home');
    expect(RouteNames.gameSetup, '/game/setup');
    expect(RouteNames.question, '/game/question');
    expect(RouteNames.results, '/game/results');
    expect(RouteNames.packs, '/packs');
    expect(RouteNames.packDetail, '/packs/:packId');
    expect(RouteNames.packNew, '/packs/new');
    expect(RouteNames.packImport, '/packs/import');
    expect(RouteNames.packEdit, '/packs/:packId/edit');
    expect(RouteNames.packEditPath('fake-pack-1'), '/packs/fake-pack-1/edit');
    expect(RouteNames.dailyChallenge, '/game/daily');
    expect(RouteNames.challenge, '/game/challenge/:challengeId');
    expect(RouteNames.leaderboard, '/leaderboard');
    expect(RouteNames.profile, '/profile');
    expect(RouteNames.settings, '/settings');
    expect(RouteNames.packDetailPath('biology quiz'), '/packs/biology%20quiz');
    expect(
      RouteNames.challengePath('challenge-1'),
      '/game/challenge/challenge-1',
    );
    expect(
      RouteNames.gameSetupPath(
        category: 'science',
        difficulty: 'easy',
        mode: 'timed',
      ),
      '/game/setup?category=science&difficulty=easy&mode=timed',
    );
    expect(RouteNames.profilePath(uid: 'player 1'), '/profile?uid=player+1');
  });

  testWidgets('all routes open their registered destination', (tester) async {
    final settingsViewModel = SettingsViewModel(
      repository: InMemorySettingsRepository(),
    );
    final GoRouter router = createAppRouter(
      onToggleTheme: (_) {},
      settingsViewModel: settingsViewModel,
    );
    addTearDown(router.dispose);
    addTearDown(settingsViewModel.dispose);
    await tester.pumpWidget(_withAppFakes(router));

    // The root shows the splash, which then hands over to sign-in.
    expect(find.byType(SplashView), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(AuthView), findsOneWidget);

    final routes = <String, Finder>{
      RouteNames.auth: find.byType(AuthView),
      RouteNames.home: find.text('Choose a game mode'),
      RouteNames.dailyChallenge: find.byType(DailyChallengeScreen),
      RouteNames.challengePath('challenge-1'): find.byType(ChallengePlayScreen),
      RouteNames.packs: find.text('Quick Maths'),
      RouteNames.packDetailPath('science'): find.text(
        'This pack was not found. It may have been deleted.',
      ),
      RouteNames.packNew: find.text('New pack'),
      RouteNames.packImport: find.text('Import a pack'),
      RouteNames.packEditPath('fake-pack-1'): find.text('Edit pack'),
      RouteNames.leaderboard: find.byType(LeaderboardView),
      RouteNames.profilePath(uid: 'test-user'): find.byType(ProfileView),
      RouteNames.settings: find.text('Settings'),
    };

    for (final entry in routes.entries) {
      final path = entry.key;
      router.go(path);
      await tester.pumpAndSettle();
      expect(entry.value, findsOneWidget, reason: 'Route $path');
    }
  });

  testWidgets('profile embeds the settings tab and applies changes', (
    tester,
  ) async {
    final settingsViewModel = SettingsViewModel(
      repository: InMemorySettingsRepository(),
    );
    final GoRouter router = createAppRouter(
      onToggleTheme: (_) {},
      settingsViewModel: settingsViewModel,
    );
    addTearDown(router.dispose);
    addTearDown(settingsViewModel.dispose);

    await tester.pumpWidget(_withAppFakes(router));
    router.go(RouteNames.profilePath(uid: fakeLocalPlayerId));
    await tester.pumpAndSettle();

    expect(find.text('QuizMaster'), findsWidgets);

    // The default test window is 800 x 600, so the wide layout's section
    // list is showing.
    await tester.tap(find.byKey(const Key('profile-nav-settings')));
    await tester.pumpAndSettle();

    expect(find.text('Appearance'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(settingsViewModel.settings.themeMode, ThemeMode.dark);
  });

  test('dependency configuration supports global and area fake switches', () {
    const allFakes = AppDependencyConfig.allFakes();
    const allReal = AppDependencyConfig.allReal();
    const mixed = AppDependencyConfig(
      useCoreFakes: true,
      useGameFakes: false,
      useDataFakes: true,
      useSocialFakes: false,
    );

    expect(allFakes.useFakes, isTrue);
    expect(allReal.useFakes, isFalse);
    expect(mixed.useFakes, isFalse);
    expect(mixed.useCoreFakes, isTrue);
    expect(mixed.useGameFakes, isFalse);
  });

  testWidgets('provider assembly selects fake and real bindings per area', (
    tester,
  ) async {
    Future<void> pumpWithCoreMode(bool useFakes) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: buildAppProviders(
            AppDependencyConfig(
              useCoreFakes: useFakes,
              coreBindings: ProviderBindings(
                fakes: <SingleChildWidget>[
                  Provider<String>.value(value: 'fake core'),
                ],
                real: <SingleChildWidget>[
                  Provider<String>.value(value: 'real core'),
                ],
              ),
            ),
          ),
          child: MaterialApp(
            home: Builder(builder: (context) => Text(context.watch<String>())),
          ),
        ),
      );
    }

    await pumpWithCoreMode(true);
    expect(find.text('fake core'), findsOneWidget);

    await pumpWithCoreMode(false);
    expect(find.text('real core'), findsOneWidget);
  });

  test('app exceptions provide user-friendly messages', () {
    expect(
      const Network().message,
      'Check your internet connection and try again.',
    );
    expect(const Timeout().message, 'The request timed out. Please try again.');
    expect(const RateLimit().message, contains('Too many requests'));
    expect(const Auth().message, contains('Authentication failed'));
    expect(const Storage().message, contains('Local data'));
  });

  test('Dio timeout and HTTP rate-limit errors are normalized', () {
    expect(
      AppException.fromError(
        DioException(
          requestOptions: RequestOptions(path: '/questions'),
          type: DioExceptionType.connectionTimeout,
        ),
      ),
      isA<Timeout>(),
    );
    expect(
      AppException.fromError(
        DioException(
          requestOptions: RequestOptions(path: '/questions'),
          response: Response(
            requestOptions: RequestOptions(path: '/questions'),
            statusCode: 429,
          ),
        ),
      ),
      isA<RateLimit>(),
    );
  });

  test('Firebase auth token failures map to a safe app exception', () {
    final exception = AppException.fromError(
      FirebaseAuthException(
        code: 'user-token-expired',
        message: 'Sensitive SDK details',
      ),
    );

    expect(exception, isA<Token>());
    expect(exception.message, isNot(contains('Sensitive SDK details')));
  });

  test('storage failures map without exposing raw storage errors', () {
    final exception = AppException.fromStorageError(
      StateError('Sensitive database details'),
    );

    expect(exception, isA<Storage>());
    expect(exception.message, isNot(contains('Sensitive database details')));
  });
}

/// The router's screens with the app's fake repositories above them, as
/// in [QuizArenaApp].
Widget _withAppFakes(GoRouter router) => MultiProvider(
  providers: buildAppProviders(const AppDependencyConfig.allFakes()),
  child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
);

/// From the sign-in screen, continues as a guest to the home screen.
Future<void> _continueAsGuest(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('auth-guest')));
  await tester.tap(find.byKey(const Key('auth-guest')));
  await tester.pumpAndSettle();
}
