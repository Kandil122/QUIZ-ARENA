import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/domain/game/game_session.dart';
import 'package:quiz_arena/domain/game/scoring.dart';
import 'package:quiz_arena/domain/models/game_config.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/game_state.dart';
import 'package:quiz_arena/domain/models/question.dart';

final DateTime _t0 = DateTime(2026, 1, 1, 12);

Duration _s(int seconds) => Duration(seconds: seconds);

Question _question(String id, String difficulty, int correctIndex) => Question(
  id: id,
  categoryId: 9,
  difficulty: difficulty,
  text: 'Question $id?',
  options: const <String>['one', 'two', 'three', 'four'],
  correctIndex: correctIndex,
  source: QuestionSource.api,
);

// q1: easy, answer 1. q2: medium, answer 2. q3: hard, answer 0.
final List<Question> _questions = <Question>[
  _question('q1', 'easy', 1),
  _question('q2', 'medium', 2),
  _question('q3', 'hard', 0),
];

// Used by Skip. s1: medium, answer 3. s2: easy, answer 0.
final List<Question> _spares = <Question>[
  _question('s1', 'medium', 3),
  _question('s2', 'easy', 0),
];

GameSession _session({
  int players = 1,
  List<Question>? questions,
  List<Question> spare = const <Question>[],
}) {
  final names = <String>[];
  final ids = <String>[];
  for (var i = 1; i <= players; i++) {
    names.add('Player $i');
    ids.add('p$i');
  }
  return GameSession(
    config: GameConfig(
      mode: players > 1 ? GameMode.passAndPlay : GameMode.solo,
      amount: 3,
      playerNames: names,
    ),
    matchId: 'match-1',
    playerIds: ids,
    questions: questions ?? _questions,
    spareQuestions: spare,
    random: Random(1),
  );
}

void main() {
  group('a solo game', () {
    test('starts in the playing state with the timer running', () {
      final session = _session();
      expect(session.state, GameState.setup);

      session.start(_t0);

      expect(session.state, GameState.playing);
      expect(session.phase, TurnPhase.answering);
      expect(session.currentQuestion.id, 'q1');
      expect(session.questionNumber, 1);
      expect(session.deadline, _t0.add(_s(20)));
    });

    test('the time left comes from the deadline', () {
      final session = _session()..start(_t0);

      expect(session.timeLeft(_t0), _s(20));
      expect(session.timeLeft(_t0.add(_s(5))), _s(15));
      // Asking again later gives the right value, nothing is reset.
      expect(session.timeLeft(_t0.add(_s(5))), _s(15));
      // Never below zero.
      expect(session.timeLeft(_t0.add(_s(99))), Duration.zero);
    });

    test('a correct answer gets base points and a time bonus', () {
      final session = _session()..start(_t0);

      session.answer(1, _t0.add(_s(10)));

      // easy = 10, time bonus ceil(10 * 10 / 20 * 0.5) = 3, no streak yet.
      expect(session.lastOutcome, AnswerOutcome.correct);
      expect(session.currentPlayer.score, 13);
      expect(session.currentPlayer.streak, 1);
      expect(session.currentPlayer.correctCount, 1);
      expect(session.phase, TurnPhase.answered);
      expect(session.selectedIndex, 1);
    });

    test('a second correct answer in a row adds the streak bonus', () {
      final session = _session()..start(_t0);
      session.answer(1, _t0.add(_s(10)));
      session.next(_t0.add(_s(11)));

      // q2 is medium: base 20, full time bonus 10, streak bonus 2.
      session.answer(2, _t0.add(_s(11)));

      expect(session.lastBreakdown.base, 20);
      expect(session.lastBreakdown.timeBonus, 10);
      expect(session.lastBreakdown.streakBonus, 2);
      expect(session.currentPlayer.score, 13 + 32);
      expect(session.currentPlayer.streak, 2);
    });

    test('a wrong answer gives no points and resets the streak', () {
      final session = _session()..start(_t0);
      session.answer(1, _t0);
      session.next(_t0);

      session.answer(0, _t0);

      expect(session.lastOutcome, AnswerOutcome.wrong);
      expect(session.lastBreakdown.total, 0);
      expect(session.currentPlayer.streak, 0);
      expect(session.currentPlayer.correctCount, 1);
      expect(session.answers.last.isCorrect, isFalse);
      expect(session.answers.last.chosenIndex, 0);
    });

    test('a timeout counts as a wrong answer', () {
      final session = _session()..start(_t0);
      session.answer(1, _t0);
      session.next(_t0);

      session.timeout(_t0.add(_s(20)));

      expect(session.lastOutcome, AnswerOutcome.timeout);
      expect(session.currentPlayer.streak, 0);
      expect(session.currentPlayer.score, 15);
      final saved = session.answers.last;
      expect(saved.chosenIndex, isNull);
      expect(saved.isCorrect, isFalse);
      expect(saved.skipped, isFalse);
      expect(saved.timeTakenMs, 20000);
    });

    test('an answer that comes after the deadline is a timeout', () {
      final session = _session()..start(_t0);

      session.answer(1, _t0.add(_s(21)));

      expect(session.lastOutcome, AnswerOutcome.timeout);
      expect(session.currentPlayer.score, 0);
    });

    test('isTimeUp is true only when the deadline has passed', () {
      final session = _session()..start(_t0);

      expect(session.isTimeUp(_t0.add(_s(19))), isFalse);
      expect(session.isTimeUp(_t0.add(_s(20))), isTrue);
    });

    test('the answer is saved with the time it took', () {
      final session = _session()..start(_t0);

      session.answer(1, _t0.add(_s(4)));

      final saved = session.answers.single;
      expect(saved.matchId, 'match-1');
      expect(saved.playerId, 'p1');
      expect(saved.questionIndex, 0);
      expect(saved.questionId, 'q1');
      expect(saved.isCorrect, isTrue);
      expect(saved.timeTakenMs, 4000);
      expect(saved.points, session.currentPlayer.score);
    });

    test('the game finishes after the last question', () {
      final session = _session()..start(_t0);
      session.answer(1, _t0);
      session.next(_t0);
      session.answer(2, _t0);
      session.next(_t0);
      expect(session.isFinished, isFalse);

      session.answer(0, _t0);

      expect(session.isFinished, isTrue);
      expect(session.state, GameState.finished);
      expect(session.answers, hasLength(3));
      expect(() => session.next(_t0), throwsStateError);
    });

    test('answering before the game starts is not allowed', () {
      final session = _session();
      expect(() => session.answer(1, _t0), throwsStateError);
    });

    test('an answer cannot be given twice', () {
      final session = _session()..start(_t0);
      session.answer(1, _t0);
      expect(() => session.answer(1, _t0), throwsStateError);
    });

    test('next is not allowed before the question is answered', () {
      final session = _session()..start(_t0);
      expect(() => session.next(_t0), throwsStateError);
    });

    test('a game needs at least one question', () {
      expect(
        () => _session(questions: const <Question>[]),
        throwsArgumentError,
      );
    });
  });

  group('50/50', () {
    test('hides two wrong options and keeps the right one', () {
      final session = _session()..start(_t0);

      session.useFiftyFifty();

      final hidden = session.removedOptions;
      expect(hidden, hasLength(2));
      expect(hidden.contains(1), isFalse); // q1 is answered by option 1
    });

    test('works only once per game', () {
      final session = _session()..start(_t0);

      session.useFiftyFifty();

      expect(session.canUseFiftyFifty, isFalse);
      expect(() => session.useFiftyFifty(), throwsStateError);
    });

    test('a hidden option cannot be chosen', () {
      final session = _session()..start(_t0);
      session.useFiftyFifty();
      final hidden = session.removedOptions.first;

      expect(() => session.answer(hidden, _t0), throwsArgumentError);
    });

    test('does not change the points and is saved with the answer', () {
      final session = _session(
        questions: <Question>[_question('h1', 'hard', 0)],
      )..start(_t0);
      session.useFiftyFifty();

      session.answer(0, _t0);

      // hard = 30, full time bonus 15, no streak: 45 (GAME_RULES example 5).
      expect(session.currentPlayer.score, 45);
      expect(session.answers.single.usedFiftyFifty, isTrue);
    });

    test('hidden options come back on the next question', () {
      final session = _session()..start(_t0);
      session.useFiftyFifty();
      session.answer(1, _t0);

      session.next(_t0);

      expect(session.removedOptions, isEmpty);
      expect(session.canUseFiftyFifty, isFalse); // already used this game
    });
  });

  group('skip', () {
    test('needs a spare question', () {
      final session = _session()..start(_t0);
      expect(session.canSkip, isFalse);
      expect(() => session.skip(_t0), throwsStateError);
    });

    test('swaps the question, gives no points and restarts the timer', () {
      final session = _session(spare: _spares)..start(_t0);
      final later = _t0.add(_s(7));

      session.skip(later);

      expect(session.currentQuestion.id, 's1');
      expect(session.phase, TurnPhase.answering);
      expect(session.deadline, later.add(_s(20)));
      expect(session.currentPlayer.score, 0);
      // The skipped question is replaced, so nothing is saved for it.
      expect(session.answers, isEmpty);
    });

    test('keeps the streak', () {
      final session = _session(spare: _spares)..start(_t0);
      session.answer(1, _t0);
      session.next(_t0);
      expect(session.currentPlayer.streak, 1);

      session.skip(_t0);

      expect(session.currentPlayer.streak, 1);
    });

    test('works only once per game', () {
      final session = _session(spare: _spares)..start(_t0);
      session.skip(_t0);
      expect(session.canSkip, isFalse);
      expect(() => session.skip(_t0), throwsStateError);
    });

    test('the new question is answered like any other', () {
      final session = _session(spare: _spares)..start(_t0);
      session.skip(_t0);

      session.answer(3, _t0); // s1 is medium, answer 3

      expect(session.lastOutcome, AnswerOutcome.correct);
      // medium 20 + full time bonus 10, no streak.
      expect(session.currentPlayer.score, 30);
    });

    test('the skipped question does not count as a finished turn', () {
      final session = _session(
        questions: <Question>[_question('only', 'easy', 1)],
        spare: _spares,
      )..start(_t0);

      session.skip(_t0);
      expect(session.isFinished, isFalse);

      session.answer(3, _t0);
      expect(session.isFinished, isTrue);
    });

    test('only the question that is answered is saved', () {
      final session = _session(spare: _spares)..start(_t0);
      session.skip(_t0);
      session.answer(3, _t0);

      expect(session.answers, hasLength(1));
      expect(session.answers.single.questionId, 's1');
      expect(session.answers.single.questionIndex, 0);
      expect(session.answers.single.skipped, isFalse);
    });
  });

  group('pass-and-play', () {
    test('starts with a hand-off and no running timer', () {
      final session = _session(players: 2)..start(_t0);

      expect(session.isPassAndPlay, isTrue);
      expect(session.phase, TurnPhase.handOff);
      expect(session.deadline, isNull);
      expect(session.currentPlayer.name, 'Player 1');
      expect(() => session.answer(1, _t0), throwsStateError);
    });

    test('the timer starts when the player is ready', () {
      final session = _session(players: 2)..start(_t0);

      session.confirmHandOff(_t0.add(_s(3)));

      expect(session.phase, TurnPhase.answering);
      expect(session.deadline, _t0.add(_s(23)));
    });

    test('players answer the same question one after the other', () {
      final session = _session(players: 2)..start(_t0);
      session.confirmHandOff(_t0);

      session.answer(1, _t0); // Player 1, q1
      session.next(_t0);
      expect(session.currentPlayer.name, 'Player 2');
      expect(session.currentQuestion.id, 'q1');
      session.confirmHandOff(_t0);
      session.answer(0, _t0); // Player 2, q1
      session.next(_t0);

      expect(session.currentPlayer.name, 'Player 1');
      expect(session.currentQuestion.id, 'q2');
      expect(session.questionNumber, 2);
    });

    test('the previous answer is hidden at the hand-off', () {
      final session = _session(players: 2)..start(_t0);
      session.confirmHandOff(_t0);
      session.answer(1, _t0);
      expect(session.selectedIndex, 1);

      session.next(_t0);

      expect(session.phase, TurnPhase.handOff);
      expect(session.selectedIndex, isNull);
      expect(session.lastOutcome, isNull);
      expect(session.removedOptions, isEmpty);
    });

    test('every player has their own score, streak and lifelines', () {
      final session = _session(players: 2, spare: _spares)..start(_t0);
      session.confirmHandOff(_t0);
      session.useFiftyFifty();
      session.answer(1, _t0);
      session.next(_t0);
      session.confirmHandOff(_t0);

      expect(session.canUseFiftyFifty, isTrue); // Player 2 has not used it
      expect(session.canSkip, isTrue);
      session.answer(0, _t0);

      final player1 = session.players[0];
      final player2 = session.players[1];
      expect(player1.score, 15);
      expect(player1.streak, 1);
      expect(player1.lifelines.fiftyFiftyLeft, 0);
      expect(player2.score, 0);
      expect(player2.streak, 0);
      expect(player2.lifelines.fiftyFiftyLeft, 1);
    });

    test('a skipped question uses the spare question of that player', () {
      final session = _session(players: 2, spare: _spares)..start(_t0);
      session.confirmHandOff(_t0);
      session.answer(1, _t0);
      session.next(_t0);
      session.confirmHandOff(_t0);

      session.skip(_t0); // Player 2 uses the second spare question

      expect(session.currentQuestion.id, 's2');
    });

    test('the game ends after every player answered every question', () {
      final session = _session(players: 2)..start(_t0);
      for (var turn = 0; turn < 6; turn++) {
        session.confirmHandOff(_t0);
        session.answer(0, _t0);
        if (!session.isFinished) session.next(_t0);
      }

      expect(session.isFinished, isTrue);
      expect(session.answers, hasLength(6));
    });

    test('the player with the most points wins', () {
      final session = _session(players: 2)..start(_t0);
      session.confirmHandOff(_t0);
      session.answer(1, _t0); // Player 1 is right
      session.next(_t0);
      session.confirmHandOff(_t0);
      session.answer(0, _t0); // Player 2 is wrong

      expect(session.winners.map((p) => p.name), <String>['Player 1']);
    });

    test('a tie has more than one winner', () {
      final session = _session(players: 3)..start(_t0);
      for (var player = 0; player < 3; player++) {
        session.confirmHandOff(_t0);
        // Everybody answers the first question wrongly.
        session.answer(0, _t0);
        session.next(_t0);
      }

      expect(session.winners, hasLength(3));
    });

    test('answers are saved per player with their own indexes', () {
      final session = _session(players: 2)..start(_t0);
      for (var turn = 0; turn < 4; turn++) {
        session.confirmHandOff(_t0);
        session.answer(1, _t0);
        session.next(_t0);
      }

      final ofPlayer2 = session.answers.where((a) => a.playerId == 'p2');
      expect(ofPlayer2.map((a) => a.questionIndex).toList(), <int>[0, 1]);
    });
  });
}
