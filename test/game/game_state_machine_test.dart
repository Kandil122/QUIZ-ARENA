import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/domain/game/game_state_machine.dart';
import 'package:quiz_arena/domain/models/game_state.dart';

void main() {
  group('GameStateMachine valid moves', () {
    test('starts in setup', () {
      final machine = GameStateMachine(totalTurns: 5);
      expect(machine.state, GameState.setup);
      expect(machine.completedTurns, 0);
    });

    test('setup -> playing', () {
      final machine = GameStateMachine(totalTurns: 5);
      machine.start();
      expect(machine.state, GameState.playing);
    });

    test('playing -> finished (early finish)', () {
      final machine = GameStateMachine(totalTurns: 5)..start();
      machine.finish();
      expect(machine.state, GameState.finished);
    });

    test('finishes by itself after the last turn', () {
      final machine = GameStateMachine(totalTurns: 3)..start();
      machine.completeTurn();
      machine.completeTurn();
      expect(machine.state, GameState.playing);
      machine.completeTurn();
      expect(machine.state, GameState.finished);
      expect(machine.completedTurns, 3);
    });

    test('canMoveTo is true only for allowed moves', () {
      final machine = GameStateMachine(totalTurns: 5);
      expect(machine.canMoveTo(GameState.playing), isTrue);
      expect(machine.canMoveTo(GameState.finished), isFalse);
      machine.start();
      expect(machine.canMoveTo(GameState.finished), isTrue);
      expect(machine.canMoveTo(GameState.setup), isFalse);
    });
  });

  group('GameStateMachine invalid moves', () {
    test('setup -> finished throws', () {
      final machine = GameStateMachine(totalTurns: 5);
      expect(
        () => machine.moveTo(GameState.finished),
        throwsA(isA<InvalidGameTransition>()),
      );
      expect(machine.state, GameState.setup);
    });

    test('setup -> setup throws', () {
      final machine = GameStateMachine(totalTurns: 5);
      expect(
        () => machine.moveTo(GameState.setup),
        throwsA(isA<InvalidGameTransition>()),
      );
    });

    test('start twice throws', () {
      final machine = GameStateMachine(totalTurns: 5)..start();
      expect(machine.start, throwsA(isA<InvalidGameTransition>()));
    });

    test('playing -> setup throws', () {
      final machine = GameStateMachine(totalTurns: 5)..start();
      expect(
        () => machine.moveTo(GameState.setup),
        throwsA(isA<InvalidGameTransition>()),
      );
    });

    test('nothing can leave finished', () {
      final machine = GameStateMachine(totalTurns: 5)
        ..start()
        ..finish();
      for (final next in GameState.values) {
        expect(
          () => machine.moveTo(next),
          throwsA(isA<InvalidGameTransition>()),
          reason: 'finished -> $next must be rejected',
        );
      }
    });

    test('completeTurn before start throws', () {
      final machine = GameStateMachine(totalTurns: 5);
      expect(machine.completeTurn, throwsA(isA<InvalidGameTransition>()));
    });

    test('completeTurn after finished throws', () {
      final machine = GameStateMachine(totalTurns: 1)
        ..start()
        ..completeTurn();
      expect(machine.state, GameState.finished);
      expect(machine.completeTurn, throwsA(isA<InvalidGameTransition>()));
    });

    test('totalTurns must be positive', () {
      expect(() => GameStateMachine(totalTurns: 0), throwsArgumentError);
      expect(() => GameStateMachine(totalTurns: -3), throwsArgumentError);
    });
  });

  test('every state pair: only the two allowed moves succeed', () {
    final allowed = {
      (GameState.setup, GameState.playing),
      (GameState.playing, GameState.finished),
    };
    for (final from in GameState.values) {
      for (final to in GameState.values) {
        final machine = GameStateMachine(totalTurns: 5);
        // Bring the machine to the "from" state through valid moves only.
        if (from != GameState.setup) machine.start();
        if (from == GameState.finished) machine.finish();

        if (allowed.contains((from, to))) {
          machine.moveTo(to);
          expect(machine.state, to);
        } else {
          expect(
            () => machine.moveTo(to),
            throwsA(isA<InvalidGameTransition>()),
            reason: '$from -> $to must be rejected',
          );
        }
      }
    }
  });
}
