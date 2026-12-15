import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/game/game_session.dart';
import '../../domain/game/scoring.dart';
import '../../domain/models/game_config.dart';
import '../../domain/models/match.dart';
import '../../domain/models/pending_score.dart';
import '../../domain/models/player.dart';
import '../../domain/models/question.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/pack_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/trivia_repository.dart';
import '../leaderboard_profile/week_id.dart';

enum GameLoadState { loading, ready, error }

/// How one answer option looks right now.
enum OptionStatus { idle, correct, wrong, dimmed, removed }

/// Has the finished game been saved to the history yet?
enum SaveState { notSaved, saving, saved, failed }

/// Tells the view-model what time it is.
///
/// The real one uses the phone clock. Tests use a fake one that they can
/// move forward by hand, so a test does not have to wait 20 seconds.
class GameClock {
  const GameClock();

  DateTime now() => DateTime.now();
}

/// State of the Question screen for the whole game.
///
/// It is provided above the screen, so rotating the device keeps the
/// question, the score and the timer. The timer works with a deadline (the
/// time when the question ends) that is kept in [GameSession], so a
/// rebuilt screen never restarts it. The rules live in [GameSession]; this
/// class loads the questions, watches the clock, and saves the finished
/// game (B-10).
class GameViewModel extends ChangeNotifier {
  GameViewModel({
    required this._trivia,
    required this._matches,
    required this._packs,
    required this._profiles,
    required this.config,
    required this.ownerId,
    required this.canCompete,
    this._clock = const GameClock(),
    this._onSaved,
    this.fixedQuestions,
  });

  /// The timer turns to its warning colour at this many seconds or less.
  static const int warningSeconds = 5;

  final TriviaRepository _trivia;
  final MatchRepository _matches;
  final PackRepository _packs;
  final ProfileRepository _profiles;
  final GameClock _clock;

  /// Called once when the finished game is saved. D uses it for the daily
  /// streak and to move the streak warning (D-15.3).
  final ValueChanged<Match>? _onSaved;

  final GameConfig config;

  /// A friend challenge brings its own questions. When this is not null,
  /// the game plays exactly these questions and loads nothing (B-14).
  final List<Question>? fixedQuestions;

  /// The id of the player who owns this phone (their Firebase uid).
  final String ownerId;

  /// True for a registered player. Only then the score is queued for the
  /// leaderboard (guests keep their history but upload nothing).
  final bool canCompete;

  GameLoadState _loadState = GameLoadState.loading;
  String? _errorMessage;
  GameSession? _session;
  DateTime? _startedAt;
  Timer? _ticker;
  int _shownSeconds = 0;
  int _secondsWhenAnswered = 0;
  SaveState _saveState = SaveState.notSaved;
  String? _saveError;
  String? _scoreId;
  bool _disposed = false;

  GameLoadState get loadState => _loadState;
  String? get errorMessage => _errorMessage;

  // ----- Loading -----

  /// Loads the questions and starts the game.
  Future<void> load() async {
    _stopTimer();
    _loadState = GameLoadState.loading;
    _errorMessage = null;
    _saveState = SaveState.notSaved;
    _saveError = null;
    _scoreId = null;
    _notify();
    try {
      final fixed = fixedQuestions;
      final all = fixed ?? await _fetchQuestions();

      // A pack or a challenge is played completely. Other games use the
      // chosen amount. The questions after them are spares, one for each
      // player, that the Skip button uses.
      var main = all;
      var spares = <Question>[];
      if (fixed == null && config.packId == null) {
        main = all.take(config.amount).toList();
        spares = all.skip(main.length).take(config.playerNames.length).toList();
      }
      if (main.isEmpty) throw const NoResults();

      // The first player is the owner of the phone. Friends get new ids.
      const uuid = Uuid();
      final playerIds = <String>[ownerId];
      for (var i = 1; i < config.playerNames.length; i++) {
        playerIds.add(uuid.v4());
      }

      final session = GameSession(
        config: config,
        matchId: uuid.v4(),
        playerIds: playerIds,
        questions: main,
        spareQuestions: spares,
      );
      final now = _clock.now();
      session.start(now);
      _startedAt = now;
      _session = session;
      _loadState = GameLoadState.ready;
      _syncTimer();
    } catch (error) {
      _errorMessage = AppException.fromError(error).message;
      _loadState = GameLoadState.error;
    }
    _notify();
  }

  Future<List<Question>> _fetchQuestions() async {
    final packId = config.packId;
    if (packId != null) {
      final pack = await _packs.get(packId);
      if (pack == null) {
        throw const NoResults('This question pack could not be found.');
      }
      return pack.toQuestions();
    }
    // Ask for a few extra questions: they are the spares for Skip.
    final wanted = min(
      config.amount + config.playerNames.length,
      GameConfig.maxAmount,
    );
    return _trivia.getQuestions(
      amount: wanted,
      categoryId: config.categoryId,
      difficulty: config.difficulty,
    );
  }

  // ----- What the screen reads -----

  // Only call these when [loadState] is ready.
  GameSession get _game => _session!;

  Question get current => _game.currentQuestion;
  int get totalQuestions => _game.totalQuestions;
  int get questionNumber => _game.questionNumber;
  int get totalSeconds => config.timePerQuestionSec;

  bool get isPassAndPlay => _game.isPassAndPlay;
  String get playerName => _game.currentPlayer.name;

  /// Score and streak of the player whose turn it is.
  int get score => _game.currentPlayer.score;
  int get streak => _game.currentPlayer.streak;

  /// The "pass the phone" screen is shown instead of the question.
  bool get isHandOff => _game.phase == TurnPhase.handOff;

  bool get answered => _game.phase == TurnPhase.answered;

  /// True after the last question was answered.
  bool get isFinished => _game.isFinished;

  bool get canUseFiftyFifty => _game.canUseFiftyFifty;
  bool get canSkip => _game.canSkip;

  /// Whole seconds left on the question, counted from the deadline.
  int get secondsLeft {
    final session = _session;
    if (session == null) return config.timePerQuestionSec;
    if (session.phase == TurnPhase.handOff) return config.timePerQuestionSec;
    if (session.phase == TurnPhase.answered) return _secondsWhenAnswered;
    final left = session.timeLeft(_clock.now());
    return (left.inMilliseconds / 1000).ceil();
  }

  /// A short message about the last answer, or null before an answer.
  String? get feedback {
    final session = _session;
    if (session == null || session.phase != TurnPhase.answered) return null;
    final outcome = session.lastOutcome;
    if (outcome == AnswerOutcome.correct) {
      return 'Correct! +${session.lastBreakdown.total} points';
    }
    if (outcome == AnswerOutcome.timeout) {
      return "Time's up! The right answer is marked.";
    }
    if (outcome == AnswerOutcome.wrong) {
      return 'Not this time. The right answer is marked.';
    }
    return null;
  }

  OptionStatus statusOf(int optionIndex) {
    final session = _game;
    if (session.removedOptions.contains(optionIndex)) {
      return OptionStatus.removed;
    }
    if (session.phase != TurnPhase.answered) return OptionStatus.idle;
    if (optionIndex == current.correctIndex) return OptionStatus.correct;
    if (optionIndex == session.selectedIndex) return OptionStatus.wrong;
    return OptionStatus.dimmed;
  }

  // ----- What the player can do -----

  void selectOption(int optionIndex) {
    final session = _session;
    if (session == null || session.phase != TurnPhase.answering) return;
    if (session.removedOptions.contains(optionIndex)) return;
    final seconds = secondsLeft;
    session.answer(optionIndex, _clock.now());
    _turnEnded(seconds);
  }

  void useFiftyFifty() {
    final session = _session;
    if (session == null || !session.canUseFiftyFifty) return;
    session.useFiftyFifty();
    _notify();
  }

  void skip() {
    final session = _session;
    if (session == null || !session.canSkip) return;
    session.skip(_clock.now());
    _syncTimer();
    _notify();
  }

  /// Moves to the next question (or the next player in pass-and-play).
  void next() {
    final session = _session;
    if (session == null || session.phase != TurnPhase.answered) return;
    if (session.isFinished) return;
    session.next(_clock.now());
    _syncTimer();
    _notify();
  }

  /// Pass-and-play: the next player is ready, the timer starts.
  void confirmHandOff() {
    final session = _session;
    if (session == null || session.phase != TurnPhase.handOff) return;
    session.confirmHandOff(_clock.now());
    _syncTimer();
    _notify();
  }

  // ----- The timer -----

  // Starts the timer while a question is being answered, and stops it in
  // every other case.
  void _syncTimer() {
    final session = _session;
    if (session == null || session.phase != TurnPhase.answering) {
      _stopTimer();
      return;
    }
    _shownSeconds = secondsLeft;
    // Look at the clock four times a second (only if it is not running).
    _ticker ??= Timer.periodic(const Duration(milliseconds: 250), (timer) {
      checkTime();
    });
  }

  void _stopTimer() {
    _ticker?.cancel();
    _ticker = null;
  }

  /// Looks at the clock. Ends the question when the time is over, and tells
  /// the screen when the number of seconds changed. The timer calls this
  /// four times a second, and tests call it by hand.
  void checkTime() {
    final session = _session;
    if (session == null || session.phase != TurnPhase.answering) {
      _stopTimer();
      return;
    }
    final now = _clock.now();
    if (session.isTimeUp(now)) {
      session.timeout(now);
      _turnEnded(0);
      return;
    }
    final seconds = secondsLeft;
    if (seconds != _shownSeconds) {
      _shownSeconds = seconds;
      _notify();
    }
  }

  // Called after an answer or a timeout.
  void _turnEnded(int secondsLeftWhenAnswered) {
    _secondsWhenAnswered = secondsLeftWhenAnswered;
    _stopTimer();
    if (_game.isFinished) {
      // Starts saving. The screen shows the state of the save.
      unawaited(_saveGame());
    }
    _notify();
  }

  // ----- Saving the finished game (B-10) -----

  SaveState get saveState => _saveState;
  String? get saveError => _saveError;

  /// The id of the saved match, for the Results screen. Null until saved.
  String? get resultsMatchId {
    if (_saveState != SaveState.saved) return null;
    return _session?.matchId;
  }

  /// Tries again after a failed save.
  Future<void> retrySave() => _saveGame();

  Future<void> _saveGame() async {
    final session = _session;
    final startedAt = _startedAt;
    if (session == null || startedAt == null) return;
    if (_saveState == SaveState.saving || _saveState == SaveState.saved) {
      return;
    }
    _saveState = SaveState.saving;
    _saveError = null;
    _notify();

    try {
      var finishedAt = _clock.now();
      if (finishedAt.isBefore(startedAt)) finishedAt = startedAt;

      // The first player is the owner of the phone.
      final owner = session.players.first;
      final match = Match(
        id: session.matchId,
        playerId: ownerId,
        mode: config.mode,
        categoryId: config.categoryId,
        difficulty: config.difficulty,
        packId: config.packId,
        challengeId: config.challengeId,
        totalQuestions: session.totalQuestions,
        points: owner.score,
        correctCount: owner.correctCount,
        startedAt: startedAt,
        finishedAt: finishedAt,
      );

      // Friends in pass-and-play are guests. The owner is a guest only when
      // not signed in with an account.
      final players = <Player>[];
      for (var i = 0; i < session.players.length; i++) {
        final progress = session.players[i];
        final isOwner = i == 0;
        players.add(
          Player(
            id: progress.id,
            nickname: progress.name,
            isGuest: isOwner ? !canCompete : true,
            createdAt: finishedAt,
          ),
        );
      }

      // Only a signed-in player on a leaderboard mode gets a pending score.
      PendingScore? pendingScore;
      if (canCompete && config.mode.countsForLeaderboard) {
        var nickname = owner.name;
        try {
          final profile = await _profiles.getProfile(ownerId);
          if (profile != null && profile.nickname.trim().isNotEmpty) {
            nickname = profile.nickname;
          }
        } on AppException catch (error) {
          debugPrint(
            'GameViewModel: profile lookup failed; using the local player '
            'name for the pending score: ${error.message}',
          );
        }
        // Created only once, so a retry never makes a second score.
        final scoreId = _scoreId ?? const Uuid().v4();
        _scoreId = scoreId;
        pendingScore = PendingScore.fromMatch(
          match,
          scoreId: scoreId,
          nickname: nickname,
          weekId: isoWeekId(finishedAt),
        );
      }

      await _matches.saveMatch(
        match,
        session.answers,
        players: players,
        pendingScore: pendingScore,
      );
      _saveState = SaveState.saved;
      _onSaved?.call(match);
    } on Conflict {
      // This match is already in the history, so there is nothing to do.
      _saveState = SaveState.saved;
    } catch (error) {
      _saveError = AppException.fromError(error).message;
      _saveState = SaveState.failed;
    }
    _notify();
  }

  // ----- Inside -----

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTimer();
    super.dispose();
  }
}
