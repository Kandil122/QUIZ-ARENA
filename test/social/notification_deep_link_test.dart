import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/app_router.dart';
import 'package:quiz_arena/app/router/core_routes.dart';
import 'package:quiz_arena/app/session/player_session.dart';
import 'package:quiz_arena/core/settings/settings_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/domain/models/auth_user.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/features/challenges/challenge_detail_view.dart';
import 'package:quiz_arena/features/game_setup/game_setup_screen.dart';
import 'package:quiz_arena/features/home/home_screen.dart';
import 'package:quiz_arena/features/settings/settings_view_model.dart';
import 'package:quiz_arena/features/splash_auth/auth_view.dart';
import 'package:quiz_arena/services/notifications/fake_notification_gateway.dart';
import 'package:quiz_arena/services/notifications/notification_host.dart';
import 'package:quiz_arena/services/notifications/notification_service.dart';

/// Taps on each kind of notification, while running and from cold start.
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

  Future<FakeNotificationGateway> pumpApp(
    WidgetTester tester, {
    bool signedIn = true,
    String? launchPayload,
  }) async {
    final gateway = FakeNotificationGateway(launchPayload: launchPayload);
    final auth = signedIn
        ? FakeAuthRepository(
            signedInAs: const AuthUser(uid: fakeLocalPlayerId, isGuest: false),
          )
        : FakeAuthRepository.withSampleAccount();
    addTearDown(auth.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ...buildAppProviders(const AppDependencyConfig.allFakes()),
          Provider<AuthRepository>.value(value: auth),
          ChangeNotifierProvider<PlayerSession>(
            create: (_) => PlayerSession(auth),
          ),
          ChangeNotifierProvider<NotificationService>(
            create: (_) => NotificationService(gateway),
          ),
        ],
        child: NotificationHost(
          router: router,
          settings: settings,
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return gateway;
  }

  group('while the app is running', () {
    testWidgets('challenge received opens the challenge to play', (
      tester,
    ) async {
      final gateway = await pumpApp(tester);
      expect(find.byType(HomeScreen), findsOneWidget);

      gateway.tap('challenge_received:sample-challenge-1');
      await tester.pumpAndSettle();

      expect(find.byType(ChallengeDetailView), findsOneWidget);
      expect(find.text('Your turn'), findsOneWidget);
    });

    testWidgets('result ready opens the finished challenge', (tester) async {
      final gateway = await pumpApp(tester);

      gateway.tap('result_ready:sample-challenge-4');
      await tester.pumpAndSettle();

      expect(find.byType(ChallengeDetailView), findsOneWidget);
      expect(find.text('QuizPharaoh won'), findsOneWidget);
    });

    testWidgets('daily reminder opens the daily challenge', (tester) async {
      final gateway = await pumpApp(tester);

      gateway.tap('daily_reminder');
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(PlaceholderScreen, 'Daily challenge'),
        findsOne,
      );
    });

    testWidgets('streak warning opens game setup', (tester) async {
      final gateway = await pumpApp(tester);

      gateway.tap('streak_warning');
      await tester.pumpAndSettle();

      expect(find.byType(GameSetupScreen), findsOneWidget);
    });

    testWidgets('an unknown payload leaves the app where it is', (
      tester,
    ) async {
      final gateway = await pumpApp(tester);

      gateway.tap('something_else');
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  group('from cold start', () {
    testWidgets('challenge received opens after splash', (tester) async {
      await pumpApp(
        tester,
        launchPayload: 'challenge_received:sample-challenge-1',
      );

      expect(find.byType(ChallengeDetailView), findsOneWidget);
      expect(find.text('Your turn'), findsOneWidget);
      // Back goes to Home, not out of the app.
      expect(router.canPop(), isTrue);
    });

    testWidgets('result ready opens after splash', (tester) async {
      await pumpApp(tester, launchPayload: 'result_ready:sample-challenge-4');

      expect(find.byType(ChallengeDetailView), findsOneWidget);
    });

    testWidgets('daily reminder opens after splash', (tester) async {
      await pumpApp(tester, launchPayload: 'daily_reminder');

      expect(
        find.widgetWithText(PlaceholderScreen, 'Daily challenge'),
        findsOne,
      );
    });

    testWidgets('streak warning opens after splash', (tester) async {
      await pumpApp(tester, launchPayload: 'streak_warning');

      expect(find.byType(GameSetupScreen), findsOneWidget);
    });

    testWidgets('signed out: the screen opens after signing in', (
      tester,
    ) async {
      await pumpApp(tester, signedIn: false, launchPayload: 'streak_warning');
      expect(find.byType(AuthView), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('auth-email')),
        FakeAuthRepository.sampleEmail,
      );
      await tester.enterText(
        find.byKey(const Key('auth-password')),
        FakeAuthRepository.samplePassword,
      );
      final submit = find.byKey(const Key('auth-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.byType(GameSetupScreen), findsOneWidget);
    });
  });
}
