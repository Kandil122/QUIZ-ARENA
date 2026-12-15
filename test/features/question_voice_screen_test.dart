import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_match_repository.dart';
import 'package:quiz_arena/data/repositories/fake_pack_repository.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/domain/models/game_config.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/features/question/game_view_model.dart';
import 'package:quiz_arena/features/question/question_screen.dart';
import 'package:quiz_arena/features/question/question_voice.dart';
import 'package:quiz_arena/services/voice/speech_service.dart';
import 'package:quiz_arena/services/voice/tts_service.dart';

import '../support/static_trivia_repository.dart';

const GameConfig _config = GameConfig(
  mode: GameMode.solo,
  amount: 3,
  playerNames: <String>['Player 1'],
);

/// The screen under test, with what the test needs to close it.
class _Screen {
  _Screen(this.game, this.voice);

  final GameViewModel game;
  final QuestionVoice voice;

  /// Closes the screen, then stops the timer and the voice. A test must do
  /// this at its end, or the timer of the game is still running.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    voice.dispose();
    game.dispose();
  }
}

/// Puts the Question screen on the screen with a fake voice.
Future<_Screen> _pump(
  WidgetTester tester, {
  required FakeTtsService tts,
  required FakeSpeechService speech,
  Size size = const Size(400, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final game = GameViewModel(
    trivia: StaticTriviaRepository(),
    matches: FakeMatchRepository(seedHistory: false),
    packs: FakePackRepository(),
    profiles: FakeProfileRepository(),
    config: _config,
    ownerId: 'owner-1',
    canCompete: false,
  );
  await game.load();
  final voice = QuestionVoice(
    tts: tts,
    speech: speech,
    game: game,
    autoRead: false,
  );

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: ChangeNotifierProvider<GameViewModel>.value(
        value: game,
        child: QuestionScreen(voice: voice),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Screen(game, voice);
}

void main() {
  testWidgets('the speaker button reads the question aloud', (tester) async {
    final tts = FakeTtsService();
    final screen = await _pump(tester, tts: tts, speech: FakeSpeechService());

    await tester.tap(find.byIcon(Icons.volume_up));
    await tester.pumpAndSettle();

    expect(tts.spoken, hasLength(1));
    expect(tts.spoken.single, startsWith('Which planet is the Red Planet?'));
    await screen.close(tester);
  });

  testWidgets('the microphone button starts and stops listening', (
    tester,
  ) async {
    final speech = FakeSpeechService();
    final screen = await _pump(tester, tts: FakeTtsService(), speech: speech);

    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();

    expect(speech.listening, isTrue);
    expect(find.byIcon(Icons.hearing), findsOneWidget);

    await tester.tap(find.byIcon(Icons.hearing));
    await tester.pumpAndSettle();

    expect(speech.listening, isFalse);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    await screen.close(tester);
  });

  testWidgets('saying a letter answers the question', (tester) async {
    final speech = FakeSpeechService();
    final screen = await _pump(tester, tts: FakeTtsService(), speech: speech);

    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();
    speech.say('option b');
    await tester.pumpAndSettle();

    expect(screen.game.answered, isTrue);
    expect(find.text('Next question'), findsOneWidget);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    await screen.close(tester);
  });

  testWidgets('a denied microphone shows a friendly message', (tester) async {
    final speech = FakeSpeechService(allowed: false);
    final screen = await _pump(tester, tts: FakeTtsService(), speech: speech);

    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();

    expect(find.text(microphoneDeniedMessage), findsOneWidget);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    await screen.close(tester);
  });

  testWidgets('a phrase that is not an answer shows help', (tester) async {
    final speech = FakeSpeechService();
    final screen = await _pump(tester, tts: FakeTtsService(), speech: speech);

    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();
    speech.say('banana');
    await tester.pumpAndSettle();

    expect(find.text(notUnderstoodMessage), findsOneWidget);
    expect(screen.game.answered, isFalse);
    await screen.close(tester);
  });

  testWidgets('the voice buttons work on a wide screen too', (tester) async {
    final tts = FakeTtsService();
    final screen = await _pump(
      tester,
      tts: tts,
      speech: FakeSpeechService(),
      size: const Size(1000, 600),
    );

    await tester.tap(find.byIcon(Icons.volume_up));
    await tester.pumpAndSettle();

    expect(tts.spoken, hasLength(1));
    await screen.close(tester);
  });

  testWidgets('without a voice the buttons say that it is not available', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final game = GameViewModel(
      trivia: StaticTriviaRepository(),
      matches: FakeMatchRepository(seedHistory: false),
      packs: FakePackRepository(),
      profiles: FakeProfileRepository(),
      config: _config,
      ownerId: 'owner-1',
      canCompete: false,
    );
    await game.load();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ChangeNotifierProvider<GameViewModel>.value(
          value: game,
          child: const QuestionScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.mic));
    await tester.pump();

    expect(find.text('Voice answers are not available.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    game.dispose();
  });
}
