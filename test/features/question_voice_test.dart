import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/repositories/fake_match_repository.dart';
import 'package:quiz_arena/data/repositories/fake_pack_repository.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/domain/models/game_config.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/features/question/game_view_model.dart';
import 'package:quiz_arena/features/question/question_voice.dart';
import 'package:quiz_arena/services/voice/speech_service.dart';
import 'package:quiz_arena/services/voice/tts_service.dart';

import '../support/static_trivia_repository.dart';

const GameConfig _solo = GameConfig(
  mode: GameMode.solo,
  amount: 3,
  playerNames: <String>['Player 1'],
);

const GameConfig _friends = GameConfig(
  mode: GameMode.passAndPlay,
  amount: 3,
  playerNames: <String>['Sara', 'Omar'],
);

const String _firstQuestionText =
    'Which planet is the Red Planet?. A. Venus. B. Mars. C. Jupiter. '
    'D. Mercury';

/// Gives the fake services time to finish what they were asked.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeTtsService tts;
  late FakeSpeechService speech;
  late GameViewModel game;
  late QuestionVoice voice;

  /// Loads a game and puts a voice next to it.
  Future<void> startGame({
    GameConfig config = _solo,
    bool autoRead = true,
    bool microphoneAllowed = true,
  }) async {
    tts = FakeTtsService();
    speech = FakeSpeechService(allowed: microphoneAllowed);
    game = GameViewModel(
      trivia: StaticTriviaRepository(),
      matches: FakeMatchRepository(seedHistory: false),
      packs: FakePackRepository(),
      profiles: FakeProfileRepository(),
      config: config,
      ownerId: 'owner-1',
      canCompete: false,
    );
    await game.load();
    voice = QuestionVoice(
      tts: tts,
      speech: speech,
      game: game,
      autoRead: autoRead,
    );
    await _settle();
  }

  tearDown(() {
    voice.dispose();
    game.dispose();
  });

  group('reading aloud', () {
    test('reads the first question by itself when auto-read is on', () async {
      await startGame();

      expect(tts.spoken, <String>[_firstQuestionText]);
    });

    test('does not read by itself when auto-read is off', () async {
      await startGame(autoRead: false);

      expect(tts.spoken, isEmpty);
    });

    test('the speaker button reads the question', () async {
      await startGame(autoRead: false);

      await voice.readAloud();

      expect(tts.spoken, <String>[_firstQuestionText]);
    });

    test('reads the next question by itself', () async {
      await startGame();

      game.selectOption(1);
      game.next();
      await _settle();

      expect(tts.spoken, hasLength(2));
      expect(tts.spoken.last, startsWith('How many continents'));
    });

    test('does not read the same question twice', () async {
      await startGame();

      // Every change in the game tells the voice again, like 50/50 here.
      game.useFiftyFifty();
      await _settle();

      expect(tts.spoken, hasLength(1));
    });

    test('stops reading when the player answers', () async {
      await startGame();
      final stopsBefore = tts.stopCount;

      game.selectOption(1);

      expect(tts.stopCount, greaterThan(stopsBefore));
    });

    test('does not read the options that 50/50 removed', () async {
      await startGame(autoRead: false);

      game.useFiftyFifty();
      await voice.readAloud();

      final text = tts.spoken.single;
      expect(text, contains('Mars'));
      var wrongOptionsRead = 0;
      for (final wrong in <String>['Venus', 'Jupiter', 'Mercury']) {
        if (text.contains(wrong)) wrongOptionsRead++;
      }
      expect(wrongOptionsRead, 1);
    });

    test('waits for the hand-off in pass-and-play', () async {
      await startGame(config: _friends);

      expect(tts.spoken, isEmpty);

      game.confirmHandOff();
      await _settle();

      expect(tts.spoken, hasLength(1));
    });

    test('stops reading when the screen is closed', () async {
      await startGame(autoRead: false);
      final other = QuestionVoice(
        tts: tts,
        speech: speech,
        game: game,
        autoRead: false,
      );
      final stopsBefore = tts.stopCount;

      other.dispose();

      expect(tts.stopCount, greaterThan(stopsBefore));
    });
  });

  group('listening', () {
    test('a letter answers the question', () async {
      await startGame(autoRead: false);

      await voice.listen();
      speech.say('b');

      expect(game.answered, isTrue);
      expect(game.statusOf(1), OptionStatus.correct);
      expect(voice.isListening, isFalse);
    });

    test('the answer text answers the question', () async {
      await startGame(autoRead: false);

      await voice.listen();
      speech.say('venus');

      expect(game.answered, isTrue);
      expect(game.statusOf(0), OptionStatus.wrong);
    });

    test('"fifty fifty" uses the lifeline', () async {
      await startGame(autoRead: false);

      await voice.listen();
      speech.say('fifty fifty');

      expect(game.canUseFiftyFifty, isFalse);
      expect(game.answered, isFalse);
    });

    test('says that it did not understand', () async {
      await startGame(autoRead: false);

      await voice.listen();
      speech.say('banana');

      expect(game.answered, isFalse);
      expect(voice.message, notUnderstoodMessage);
      expect(voice.isListening, isFalse);
    });

    test('a removed option cannot be answered', () async {
      await startGame(autoRead: false);
      game.useFiftyFifty();
      var removed = 0;
      for (var i = 0; i < 4; i++) {
        if (game.statusOf(i) == OptionStatus.removed) removed = i;
      }
      final letters = <String>['a', 'b', 'c', 'd'];

      await voice.listen();
      speech.say(letters[removed]);

      expect(game.answered, isFalse);
    });

    test('the second tap stops listening', () async {
      await startGame(autoRead: false);

      await voice.listen();
      expect(voice.isListening, isTrue);
      expect(speech.listening, isTrue);

      await voice.listen();
      expect(voice.isListening, isFalse);
      expect(speech.listening, isFalse);
    });

    test('stops the reading before it listens', () async {
      await startGame();
      final stopsBefore = tts.stopCount;

      await voice.listen();

      expect(tts.stopCount, greaterThan(stopsBefore));
    });

    test('shows a friendly message when the microphone is denied', () async {
      await startGame(autoRead: false, microphoneAllowed: false);

      await voice.listen();

      expect(voice.message, microphoneDeniedMessage);
      expect(voice.isListening, isFalse);
      expect(speech.listening, isFalse);
    });
  });
}
