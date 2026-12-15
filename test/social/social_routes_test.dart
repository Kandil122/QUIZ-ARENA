import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/app_router.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/core/settings/settings_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/domain/models/auth_user.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/features/challenges/challenge_detail_view.dart';
import 'package:quiz_arena/features/leaderboard_profile/leaderboard_view.dart';
import 'package:quiz_arena/features/leaderboard_profile/profile_view.dart';
import 'package:quiz_arena/features/results/results_screen.dart';
import 'package:quiz_arena/features/results/results_view_model.dart';
import 'package:quiz_arena/features/settings/settings_view_model.dart';
import 'package:quiz_arena/features/splash_auth/auth_view.dart';
import 'package:quiz_arena/features/splash_auth/splash_view.dart';

void main() {
  late SettingsViewModel settings;
  late GoRouter router;

  setUp(() {
    settings = SettingsViewModel(repository: InMemorySettingsRepository());
    router = createAppRouter(
      onToggleTheme: (_) {},
      settingsViewModel: settings,
    );
  });

  tearDown(() {
    router.dispose();
    settings.dispose();
  });

  /// The app's fakes, optionally with a different [auth] on top.
  Future<void> pumpApp(WidgetTester tester, {AuthRepository? auth}) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ...buildAppProviders(const AppDependencyConfig.allFakes()),
          if (auth != null) Provider<AuthRepository>.value(value: auth),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> logIn(WidgetTester tester, String email, String password) async {
    await tester.enterText(find.byKey(const Key('auth-email')), email);
    await tester.enterText(find.byKey(const Key('auth-password')), password);
    await tapKey(tester, 'auth-submit');
  }

  testWidgets('signed out: splash, then sign-in screen', (tester) async {
    await pumpApp(tester);

    expect(find.byType(SplashView), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(AuthView), findsOneWidget);
  });

  testWidgets('signed in: splash goes straight home', (tester) async {
    final auth = FakeAuthRepository(
      signedInAs: const AuthUser(uid: fakeLocalPlayerId, isGuest: false),
    );
    addTearDown(auth.dispose);
    await pumpApp(tester, auth: auth);
    await tester.pumpAndSettle();

    expect(find.text('Choose a game mode'), findsOneWidget);
  });

  testWidgets('the sample account logs in and fills profile and leaderboard', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();

    await logIn(
      tester,
      FakeAuthRepository.sampleEmail,
      FakeAuthRepository.samplePassword,
    );
    expect(find.text('Choose a game mode'), findsOneWidget);

    unawaited(router.push(RouteNames.profilePath()));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileView), findsOneWidget);
    expect(find.text('QuizMaster'), findsWidgets);

    router.go(RouteNames.leaderboard);
    await tester.pumpAndSettle();
    expect(find.byType(LeaderboardView), findsOneWidget);
    expect(find.text('You'), findsWidgets);
  });

  testWidgets('a wrong password shows the error and stays on sign-in', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();

    await logIn(tester, FakeAuthRepository.sampleEmail, 'wrong-password');

    expect(find.text('Wrong email or password.'), findsOneWidget);
    expect(find.byType(AuthView), findsOneWidget);
  });

  testWidgets('a guest reaches home and sees the guest profile', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();

    await tapKey(tester, 'auth-guest');
    expect(find.text('Choose a game mode'), findsOneWidget);
    expect(find.text('Solo'), findsOneWidget);
    expect(find.text('Challenge a friend'), findsNothing);

    unawaited(router.push(RouteNames.profilePath()));
    await tester.pumpAndSettle();
    await tapKey(tester, 'profile-nav-settings');
    expect(find.byKey(const Key('profile-create-account')), findsOneWidget);

    await tapKey(tester, 'profile-create-account');
    expect(find.byType(AuthView), findsOneWidget);
  });

  testWidgets('profile settings show A\'s settings and sign out', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();
    await logIn(
      tester,
      FakeAuthRepository.sampleEmail,
      FakeAuthRepository.samplePassword,
    );
    unawaited(router.push(RouteNames.profilePath()));
    await tester.pumpAndSettle();

    await tapKey(tester, 'profile-nav-settings');
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.byKey(const Key('profile-settings-placeholder')), findsNothing);

    await tapKey(tester, 'profile-sign-out');
    expect(find.byType(AuthView), findsOneWidget);
  });

  testWidgets('password recovery confirms and stays on the screen', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();

    await tapKey(tester, 'auth-forgot-password');
    await tester.enterText(
      find.byKey(const Key('auth-email')),
      FakeAuthRepository.sampleEmail,
    );
    await tapKey(tester, 'auth-submit');

    expect(
      find.text('If that email has an account, a reset link is on its way.'),
      findsOneWidget,
    );
    expect(find.byType(AuthView), findsOneWidget);
  });

  testWidgets('a challenge on the profile opens its detail screen', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      signedInAs: const AuthUser(uid: fakeLocalPlayerId, isGuest: false),
    );
    addTearDown(auth.dispose);
    await pumpApp(tester, auth: auth);
    await tester.pumpAndSettle();

    unawaited(router.push(RouteNames.profilePath()));
    await tester.pumpAndSettle();
    await tapKey(tester, 'profile-nav-challenges');
    final first = find.textContaining('From ');
    await tester.tap(first.first);
    await tester.pumpAndSettle();

    expect(find.byType(ChallengeDetailView), findsOneWidget);
    expect(find.byKey(const Key('challenge-outcome')), findsOneWidget);
  });

  testWidgets('a game in the profile history opens its review', (tester) async {
    final auth = FakeAuthRepository(
      signedInAs: const AuthUser(uid: fakeLocalPlayerId, isGuest: false),
    );
    addTearDown(auth.dispose);
    await pumpApp(tester, auth: auth);
    await tester.pumpAndSettle();

    unawaited(router.push(RouteNames.profilePath()));
    await tester.pumpAndSettle();
    await tapKey(tester, 'profile-nav-history');
    await tapKey(tester, 'profile-match-fake-match-1');

    expect(find.byType(ResultsScreen), findsOneWidget);
    final results = tester.element(find.byType(ResultsScreen));
    expect(
      Provider.of<ResultsViewModel>(results, listen: false).matchId,
      'fake-match-1',
    );
  });
}
