import 'dart:math';

import '../models/game_config.dart';
import '../models/game_state.dart';
import '../models/match_answer.dart';
import '../models/question.dart';
import '../models/score_breakdown.dart';
import 'game_state_machine.dart';
import 'lifelines.dart';
import 'scoring.dart';

/// What the player sees while the game is in the "playing" stage.
enum TurnPhase {
  /// "Pass the phone to ..." (pass-and-play only). The timer is not running.
  handOff,

  /// The question is shown and the timer is running.
  answering,

  /// The player answered, or the time ran out. The result is shown.
  answered,
}

/// Everything we know about one player during a game.
class PlayerProgress {
  PlayerProgress({required this.id, required this.name});

  final String id;
  final String name;

  int score = 0;

  /// Correct answers in a row.
  int streak = 0;

  int correctCount = 0;

  /// How many answers were saved for this player. It is used as the
  /// question_index of the next saved answer.
  int savedAnswers = 0;

  final PlayerLifelines lifelines = PlayerLifelines();
}

/// One game from the first question to the last, for one or more players.
///
/// Pure Dart, no Flutter imports. The view-model calls these methods and
/// passes the current time in, so the rules can be tested without a clock.
/// The rules are in docs/GAME_RULES.md. Owner: Member B.
///
/// How a game runs:
///  1. [start]
///  2. the player calls [answer], [useFiftyFifty] or [skip]; if the time
///     runs out the view-model calls [timeout]
///  3. [next] moves to the next player or the next question
///  4. after the last turn [state] becomes [GameState.finished]
///
/// In pass-and-play every player answers the same question, one after the
/// other, and a hand-off step comes before each turn ([confirmHandOff]).
class GameSession {
  GameSession({
    required this.config,
    required this.matchId,
    required List<String> playerIds,
    required this.questions,
    this.spareQuestions = const <Question>[],
    Random? random,
  }) : players = _makePlayers(playerIds, config.playerNames),
       _random = random ?? Random(),
       _machine = GameStateMachine(
         totalTurns: questions.length * playerIds.length,
       ),
       _currentQuestion = questions.first;

  // One PlayerProgress for every player (an id and a name for each).
  static List<PlayerProgress> _makePlayers(
    List<String> ids,
    List<String> names,
  ) {
    final players = <PlayerProgress>[];
    for (var i = 0; i < ids.length; i++) {
      players.add(PlayerProgress(id: ids[i], name: names[i]));
    }
    return players;
  }

  final GameConfig config;
  final String matchId;

  /// The questions every player answers, in order.
  final List<Question> questions;

  /// Extra questions used by Skip. Player 1 uses the first one, player 2
  /// the second one, and so on.
  final List<Question> spareQuestions;

  final List<PlayerProgress> players;

  final Random _random;
  final GameStateMachine _machine;
  final List<MatchAnswer> _answers = <MatchAnswer>[];
  final Set<int> _removedOptions = <int>{};

  TurnPhase _phase = TurnPhase.answering;
  int _questionNumber = 0; // 0-based position in [questions]
  int _playerIndex = 0;
  Question _currentQuestion;
  DateTime? _deadline;
  bool _usedFiftyFifty = false; // on the question that is shown now
  int? _selectedIndex;
  AnswerOutcome? _lastOutcome;
  ScoreBreakdown _lastBreakdown = ScoreBreakdown.zero;

  // ----- What the screen reads -----

  GameState get state => _machine.state;
  bool get isFinished => _machine.state == GameState.finished;
  TurnPhase get phase => _phase;

  int get totalQuestions => questions.length;

  /// 1-based number of the question that is shown.
  int get questionNumber => _questionNumber + 1;

  Question get currentQuestion => _currentQuestion;
  int get playerIndex => _playerIndex;
  PlayerProgress get currentPlayer => players[_playerIndex];

  /// True when two or more friends share the phone.
  bool get isPassAndPlay => players.length > 1;

  /// Options hidden by 50/50 on the question that is shown.
  Set<int> get removedOptions => _removedOptions;

  /// The option the player chose, or null (nothing chosen yet, or timeout).
  int? get selectedIndex => _selectedIndex;

  /// What happened on the last finished turn.
  AnswerOutcome? get lastOutcome => _lastOutcome;

  /// The points of the last finished turn.
  ScoreBreakdown get lastBreakdown => _lastBreakdown;

  /// Every answer saved so far, in the order they happened.
  List<MatchAnswer> get answers => _answers;

  Duration get totalTime => Duration(seconds: config.timePerQuestionSec);

  /// When the timer of the shown question runs out. Null when no timer is
  /// running (hand-off or already answered).
  DateTime? get deadline => _deadline;

  /// The player (or players, on a tie) with the highest score.
  List<PlayerProgress> get winners {
    var best = 0;
    for (final player in players) {
      if (player.score > best) best = player.score;
    }
    final winners = <PlayerProgress>[];
    for (final player in players) {
      if (player.score == best) winners.add(player);
    }
    return winners;
  }

  bool get canUseFiftyFifty =>
      _phase == TurnPhase.answering && currentPlayer.lifelines.canUseFiftyFifty;

  /// Skip needs a spare question for this player.
  bool get canSkip =>
      _phase == TurnPhase.answering &&
      currentPlayer.lifelines.canUseSkip &&
      _playerIndex < spareQuestions.length;

  /// Time left on the shown question, never below zero.
  Duration timeLeft(DateTime now) {
    final deadline = _deadline;
    if (deadline == null) return totalTime;
    var left = deadline.difference(now);
    if (left < Duration.zero) left = Duration.zero;
    if (left > totalTime) left = totalTime;
    return left;
  }

  /// True when the timer is running and the time is over.
  bool isTimeUp(DateTime now) {
    final deadline = _deadline;
    if (_phase != TurnPhase.answering || deadline == null) return false;
    return !now.isBefore(deadline);
  }

  // ----- What the player can do -----

  /// Starts the game: setup -> playing.
  void start(DateTime now) {
    _machine.start();
    _beginTurn(now);
  }

  /// Pass-and-play: the next player pressed "I'm ready". The timer starts.
  void confirmHandOff(DateTime now) {
    _requirePhase(TurnPhase.handOff);
    _startTimer(now);
  }

  /// The player chose option [optionIndex].
  ///
  /// If the time is already over, the answer counts as a timeout.
  void answer(int optionIndex, DateTime now) {
    _requirePhase(TurnPhase.answering);
    if (optionIndex < 0 || optionIndex >= _currentQuestion.options.length) {
      throw ArgumentError.value(optionIndex, 'optionIndex', 'not an option');
    }
    if (_removedOptions.contains(optionIndex)) {
      throw ArgumentError.value(optionIndex, 'optionIndex', 'was removed');
    }
    if (isTimeUp(now)) {
      timeout(now);
      return;
    }

    final left = timeLeft(now);
    final isCorrect = optionIndex == _currentQuestion.correctIndex;
    final breakdown = isCorrect
        ? Scoring.scoreCorrectAnswer(
            difficulty: _scoringDifficulty,
            timeLeft: left,
            totalTime: totalTime,
            streakBefore: currentPlayer.streak,
          )
        : ScoreBreakdown.zero;
    _finishTurn(
      outcome: isCorrect ? AnswerOutcome.correct : AnswerOutcome.wrong,
      chosenIndex: optionIndex,
      breakdown: breakdown,
      timeTaken: totalTime - left,
    );
  }

  /// The time ran out. It counts as a wrong answer.
  void timeout(DateTime now) {
    _requirePhase(TurnPhase.answering);
    _finishTurn(
      outcome: AnswerOutcome.timeout,
      chosenIndex: null,
      breakdown: ScoreBreakdown.zero,
      timeTaken: totalTime,
    );
  }

  /// 50/50: hides two wrong options. Once per player per game.
  void useFiftyFifty() {
    _requirePhase(TurnPhase.answering);
    if (!currentPlayer.lifelines.canUseFiftyFifty) {
      throw StateError('50/50 was already used');
    }
    final hidden = Lifelines.fiftyFifty(
      correctIndex: _currentQuestion.correctIndex,
      optionCount: _currentQuestion.options.length,
      random: _random,
    );
    currentPlayer.lifelines.useFiftyFifty();
    _removedOptions.addAll(hidden);
    _usedFiftyFifty = true;
  }

  /// Skip: no points, the streak stays, and a spare question replaces this
  /// one. The timer starts again. Once per player per game.
  void skip(DateTime now) {
    _requirePhase(TurnPhase.answering);
    if (!canSkip) {
      throw StateError('Skip is not available');
    }
    // The skipped question is not saved: it is replaced, so the game still
    // has the same number of questions (3 of 3, not 3 of 4).
    final player = currentPlayer;
    player.streak = Scoring.nextStreak(player.streak, AnswerOutcome.skipped);
    player.lifelines.useSkip();

    _currentQuestion = spareQuestions[_playerIndex];
    _removedOptions.clear();
    _usedFiftyFifty = false;
    _startTimer(now);
  }

  /// Moves to the next player, or to the next question after the last
  /// player. Only possible after a turn is finished and the game is not
  /// over yet.
  void next(DateTime now) {
    _requirePhase(TurnPhase.answered);
    if (isFinished) {
      throw StateError('The game is over');
    }
    if (_playerIndex < players.length - 1) {
      _playerIndex++;
    } else {
      _playerIndex = 0;
      _questionNumber++;
    }
    _beginTurn(now);
  }

  // ----- Inside -----

  // Pack questions have no difficulty (an empty text). They are worth the
  // same as a medium question.
  String get _scoringDifficulty {
    final difficulty = _currentQuestion.difficulty;
    return difficulty.isEmpty ? 'medium' : difficulty;
  }

  void _beginTurn(DateTime now) {
    _currentQuestion = questions[_questionNumber];
    _removedOptions.clear();
    _usedFiftyFifty = false;
    _selectedIndex = null;
    _lastOutcome = null;
    _lastBreakdown = ScoreBreakdown.zero;
    if (isPassAndPlay) {
      _phase = TurnPhase.handOff;
      _deadline = null;
    } else {
      _startTimer(now);
    }
  }

  void _startTimer(DateTime now) {
    _phase = TurnPhase.answering;
    _deadline = now.add(totalTime);
  }

  void _finishTurn({
    required AnswerOutcome outcome,
    required int? chosenIndex,
    required ScoreBreakdown breakdown,
    required Duration timeTaken,
  }) {
    final player = currentPlayer;
    _saveAnswer(
      chosenIndex: chosenIndex,
      skipped: false,
      points: breakdown.total,
      timeTaken: timeTaken,
    );
    player.score += breakdown.total;
    player.streak = Scoring.nextStreak(player.streak, outcome);
    if (outcome == AnswerOutcome.correct) player.correctCount++;

    _selectedIndex = chosenIndex;
    _lastOutcome = outcome;
    _lastBreakdown = breakdown;
    _phase = TurnPhase.answered;
    _deadline = null;
    // After the last turn of the game this moves to "finished".
    _machine.completeTurn();
  }

  void _saveAnswer({
    required int? chosenIndex,
    required bool skipped,
    required int points,
    required Duration timeTaken,
  }) {
    final player = currentPlayer;
    _answers.add(
      MatchAnswer.fromQuestion(
        matchId: matchId,
        playerId: player.id,
        questionIndex: player.savedAnswers,
        question: _currentQuestion,
        chosenIndex: chosenIndex,
        timeTakenMs: timeTaken.inMilliseconds,
        usedFiftyFifty: _usedFiftyFifty,
        skipped: skipped,
        points: points,
      ),
    );
    player.savedAnswers++;
  }

  void _requirePhase(TurnPhase expected) {
    if (_machine.state != GameState.playing &&
        !(expected == TurnPhase.answered && isFinished)) {
      throw StateError('The game is not being played');
    }
    if (_phase != expected) {
      throw StateError('Not allowed now: the phase is $_phase');
    }
  }
}
