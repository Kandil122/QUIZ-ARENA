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
import 'package:quiz_arena/data/repositories/fake_trivia_repository.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';
import 'package:quiz_arena/features/game_setup/game_setup_screen.dart';
import 'package:quiz_arena/features/game_shared/results_link.dart';
import 'package:quiz_arena/features/leaderboard_profile/leaderboard_view.dart';
import 'package:quiz_arena/features/leaderboard_profile/profile_view.dart';
import 'package:quiz_arena/features/question/daily_challenge_screen.dart';
import 'package:quiz_arena/features/question_packs/pack_editor_screen.dart';
import 'package:quiz_arena/features/settings/settings_view_model.dart';
import 'package:quiz_arena/services/voice/speech_service.dart';

const ValueKey<String> _micKey = ValueKey<String>('voice-commands-button');

/// B-15: the voice commands of the main screens, on the whole app with
/// fake data and a fake microphone.
void main() {
  late SettingsViewModel settings;
  late GoRouter router;
  late FakeSpeechService speech;

  /// Starts the app on [location] with a fake microphone.
  Future<void> openApp(
    WidgetTester tester, {
    String location = RouteNames.home,
    bool microphoneAllowed = true,
  }) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    settings = SettingsViewModel(repository: InMemorySettingsRepository());
    addTearDown(settings.dispose);
    router = createAppRouter(
      onToggleTheme: (_) {},
      settingsViewModel: settings,
    );
    addTearDown(router.dispose);
    speech = FakeSpeechService(allowed: microphoneAllowed);

    await tester.pumpWidget(
      MultiProvider(
        providers: <SingleChildWidget>[
          ...buildAppProviders(const AppDependencyConfig.allFakes()),
          Provider<TriviaRepository>.value(
            value: FakeTriviaRepository(random: Random(1)),
          ),
          Provider<SpeechService>.value(value: speech),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    router.go(location);
    await tester.pumpAndSettle();
  }

  /// Taps the microphone and acts like the player who says [words].
  Future<void> say(WidgetTester tester, String words) async {
    await tester.tap(find.byKey(_micKey));
    await tester.pumpAndSettle();
    speech.say(words);
    await tester.pumpAndSettle();
  }

  group('Home', () {
    testWidgets('"play solo" opens the game setup', (tester) async {
      await openApp(tester);

      await say(tester, 'play solo');

      expect(find.byType(GameSetupScreen), findsOneWidget);
    });

    testWidgets('"pass and play" opens the setup with player names', (
      tester,
    ) async {
      await openApp(tester);

      await say(tester, 'pass and play');

      expect(find.byType(GameSetupScreen), findsOneWidget);
      expect(find.text('Player 1 name'), findsOneWidget);
    });

    testWidgets('"daily challenge" opens the daily challenge', (tester) async {
      await openApp(tester);

      await say(tester, 'daily challenge');

      expect(find.byType(DailyChallengeScreen), findsOneWidget);
    });

    testWidgets('"leaderboard" opens the leaderboards', (tester) async {
      await openApp(tester);

      await say(tester, 'leaderboard');

      expect(find.byType(LeaderboardView), findsOneWidget);
    });

    testWidgets('"packs" opens the question packs', (tester) async {
      await openApp(tester);

      await say(tester, 'packs');

      expect(find.text('Quick Maths'), findsOneWidget);
    });

    testWidgets('"profile" opens the profile', (tester) async {
      await openApp(tester);

      await say(tester, 'profile');

      expect(find.byType(ProfileView), findsOneWidget);
    });

    testWidgets('a phrase that is not a command shows help', (tester) async {
      await openApp(tester);

      await say(tester, 'open the window');

      expect(
        find.text('I did not understand "open the window".'),
        findsOneWidget,
      );
      expect(find.text('Choose a game mode'), findsOneWidget);
    });

    testWidgets('a denied microphone shows a friendly message', (tester) async {
      await openApp(tester, microphoneAllowed: false);

      await tester.tap(find.byKey(_micKey));
      await tester.pumpAndSettle();

      expect(find.text(microphoneDeniedMessage), findsOneWidget);
    });
  });

  group('Game setup', () {
    testWidgets('"hard" selects the hard difficulty', (tester) async {
      await openApp(tester, location: RouteNames.gameSetup);

      await say(tester, 'hard');

      final hard = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Hard'),
      );
      expect(hard.selected, isTrue);
    });

    testWidgets('a category name selects the category', (tester) async {
      await openApp(tester, location: RouteNames.gameSetup);

      await say(tester, 'geography');

      expect(find.text('Geography'), findsOneWidget);
    });

    testWidgets('"start" starts the game', (tester) async {
      await openApp(tester, location: RouteNames.gameSetup);

      await say(tester, 'start');

      expect(find.textContaining('Question 1 of'), findsOneWidget);
      // Leave the game, so its timer stops before the test ends.
      router.go(RouteNames.home);
      await tester.pumpAndSettle();
    });
  });

  group('Results', () {
    testWidgets('"play again" opens the game setup', (tester) async {
      await openApp(tester, location: resultsLocation('fake-match-4'));

      await say(tester, 'play again');

      expect(find.byType(GameSetupScreen), findsOneWidget);
    });

    testWidgets('"home" goes to the home screen', (tester) async {
      await openApp(tester, location: resultsLocation('fake-match-4'));

      await say(tester, 'home');

      expect(find.text('Choose a game mode'), findsOneWidget);
    });
  });

  group('Leaderboards and profile', () {
    testWidgets('"weekly" and "global" change the leaderboard tab', (
      tester,
    ) async {
      await openApp(tester, location: RouteNames.leaderboard);
      // The leaderboard tabs use the DefaultTabController.
      int shownTab() =>
          DefaultTabController.of(tester.element(find.byType(TabBar))).index;

      await say(tester, 'weekly');
      expect(shownTab(), 1);

      await say(tester, 'global');
      expect(shownTab(), 0);
    });

    testWidgets('"history" and "my challenges" open those tabs', (
      tester,
    ) async {
      await openApp(tester, location: RouteNames.profile);
      final tabBar = find.byType(TabBar);

      await say(tester, 'history');
      expect(tester.widget<TabBar>(tabBar).controller!.index, 1);

      await say(tester, 'my challenges');
      expect(tester.widget<TabBar>(tabBar).controller!.index, 2);
    });
  });

  group('Question packs', () {
    testWidgets('"new pack" opens the pack editor', (tester) async {
      await openApp(tester, location: RouteNames.packs);

      await say(tester, 'new pack');

      expect(find.byType(PackEditorScreen), findsOneWidget);
    });

    testWidgets('"play" with a pack name opens the game setup', (tester) async {
      await openApp(tester, location: RouteNames.packs);

      await say(tester, 'play quick maths');

      expect(find.byType(GameSetupScreen), findsOneWidget);
    });
  });
}
