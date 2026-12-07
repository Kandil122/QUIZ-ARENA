import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;
import 'package:go_router/go_router.dart';
import 'package:quiz_arena/app/app.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/app/router/app_router.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/theme/theme_extensions.dart';

void main() {
  testWidgets('app starts at the splash placeholder', (tester) async {
    await tester.pumpWidget(const QuizArenaApp());

    expect(find.text('Splash placeholder'), findsOneWidget);
  });

  testWidgets('theme button toggles the app to dark mode', (tester) async {
    await tester.pumpWidget(const QuizArenaApp(themeMode: ThemeMode.light));

    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.light,
    );
    await tester.tap(find.byTooltip('Switch to dark mode'));
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
    );
    expect(find.byTooltip('Switch to light mode'), findsOneWidget);
  });

  testWidgets('app switches between light and dark themes', (tester) async {
    await tester.pumpWidget(
      QuizArenaApp(key: UniqueKey(), themeMode: ThemeMode.light),
    );

    final lightContext = tester.element(find.byType(Scaffold));
    expect(Theme.of(lightContext).brightness, Brightness.light);

    await tester.pumpWidget(
      QuizArenaApp(key: UniqueKey(), themeMode: ThemeMode.dark),
    );

    final darkContext = tester.element(find.byType(Scaffold));
    expect(Theme.of(darkContext).brightness, Brightness.dark);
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
    expect(RouteNames.home, '/home');
    expect(RouteNames.gameSetup, '/game/setup');
    expect(RouteNames.question, '/game/question');
    expect(RouteNames.results, '/game/results');
    expect(RouteNames.packs, '/packs');
    expect(RouteNames.leaderboard, '/leaderboard');
    expect(RouteNames.profile, '/profile');
    expect(RouteNames.settings, '/settings');
  });

  test('all routes open a placeholder destination', () async {
    final GoRouter router = createAppRouter(onToggleTheme: (brightness) {});

    for (final path in <String>[
      RouteNames.splash,
      RouteNames.auth,
      RouteNames.home,
      RouteNames.gameSetup,
      RouteNames.question,
      RouteNames.results,
      RouteNames.dailyChallenge,
      RouteNames.challenge,
      RouteNames.packs,
      RouteNames.packDetailPath('science'),
      RouteNames.leaderboard,
      '${RouteNames.profile}?uid=test-user',
      RouteNames.settings,
    ]) {
      router.go(path);
      expect(
        router.routeInformationProvider.value.uri.path,
        path.split('?').first,
      );
    }

    router.dispose();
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
}
