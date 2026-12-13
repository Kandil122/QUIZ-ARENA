import '../models/game_state.dart';

/// Thrown when someone asks the machine for a move that is not allowed,
/// for example going from [GameState.setup] straight to [GameState.finished].
class InvalidGameTransition implements Exception {
  const InvalidGameTransition(this.from, this.to);

  final GameState from;
  final GameState to;

  @override
  String toString() => 'InvalidGameTransition: cannot go from $from to $to';
}

/// Controls the stage of one game: setup -> playing -> finished.
///
/// Pure Dart, no Flutter imports. Owner: Member B.
///
/// The only allowed moves are:
///   setup   -> playing
///   playing -> finished
/// [GameState.finished] is the end: a new game needs a new machine.
class GameStateMachine {
  GameStateMachine({required this.totalTurns}) {
    if (totalTurns <= 0) {
      throw ArgumentError.value(
        totalTurns,
        'totalTurns',
        'must be greater than zero',
      );
    }
  }

  /// How many questions must be completed before the game ends.
  /// In pass-and-play this is (questions x players).
  final int totalTurns;

  GameState _state = GameState.setup;
  int _completedTurns = 0;

  GameState get state => _state;

  int get completedTurns => _completedTurns;

  /// The table of allowed moves. Anything not listed here is invalid.
  bool canMoveTo(GameState next) {
    if (_state == GameState.setup) return next == GameState.playing;
    if (_state == GameState.playing) return next == GameState.finished;
    return false; // finished: no way out
  }

  void moveTo(GameState next) {
    if (!canMoveTo(next)) {
      throw InvalidGameTransition(_state, next);
    }
    _state = next;
  }

  /// setup -> playing.
  void start() => moveTo(GameState.playing);

  /// Ends the game early (for example the player quits).
  /// playing -> finished.
  void finish() => moveTo(GameState.finished);

  /// Call once after each question is answered, skipped or timed out.
  /// When the last turn is completed the game finishes by itself.
  void completeTurn() {
    if (_state != GameState.playing) {
      // Completing a turn only makes sense while playing.
      throw InvalidGameTransition(_state, GameState.playing);
    }
    _completedTurns++;
    if (_completedTurns >= totalTurns) {
      moveTo(GameState.finished);
    }
  }
}
