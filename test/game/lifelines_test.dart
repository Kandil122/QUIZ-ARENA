import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/domain/game/lifelines.dart';

void main() {
  group('fifty-fifty', () {
    test('always removes two different wrong options, never the correct', () {
      // Try every correct index with many random seeds.
      for (var correct = 0; correct < 4; correct++) {
        for (var seed = 0; seed < 200; seed++) {
          final removed = Lifelines.fiftyFifty(
            correctIndex: correct,
            optionCount: 4,
            random: Random(seed),
          );
          expect(removed.length, 2);
          expect(removed[0], isNot(removed[1]));
          expect(removed, isNot(contains(correct)));
          for (final index in removed) {
            expect(index, inInclusiveRange(0, 3));
          }
        }
      }
    });

    test('leaves the correct option and exactly one wrong option', () {
      final removed = Lifelines.fiftyFifty(
        correctIndex: 2,
        optionCount: 4,
        random: Random(1),
      );
      final remaining = [
        for (var i = 0; i < 4; i++)
          if (!removed.contains(i)) i,
      ];
      expect(remaining.length, 2);
      expect(remaining, contains(2));
    });

    test('same seed gives the same result', () {
      final first = Lifelines.fiftyFifty(
        correctIndex: 0,
        optionCount: 4,
        random: Random(42),
      );
      final second = Lifelines.fiftyFifty(
        correctIndex: 0,
        optionCount: 4,
        random: Random(42),
      );
      expect(first, second);
    });

    test('needs at least 3 options', () {
      expect(
        () => Lifelines.fiftyFifty(correctIndex: 0, optionCount: 2),
        throwsArgumentError,
      );
    });

    test('correct index must be valid', () {
      expect(
        () => Lifelines.fiftyFifty(correctIndex: 4, optionCount: 4),
        throwsArgumentError,
      );
      expect(
        () => Lifelines.fiftyFifty(correctIndex: -1, optionCount: 4),
        throwsArgumentError,
      );
    });
  });

  group('player lifelines', () {
    test('a new player has one of each', () {
      final lifelines = PlayerLifelines();
      expect(lifelines.fiftyFiftyLeft, 1);
      expect(lifelines.skipLeft, 1);
      expect(lifelines.canUseFiftyFifty, isTrue);
      expect(lifelines.canUseSkip, isTrue);
    });

    test('50/50 can be used only once', () {
      final lifelines = PlayerLifelines()..useFiftyFifty();
      expect(lifelines.canUseFiftyFifty, isFalse);
      expect(lifelines.useFiftyFifty, throwsStateError);
    });

    test('skip can be used only once', () {
      final lifelines = PlayerLifelines()..useSkip();
      expect(lifelines.canUseSkip, isFalse);
      expect(lifelines.useSkip, throwsStateError);
    });

    test('using one hint does not use the other', () {
      final lifelines = PlayerLifelines()..useFiftyFifty();
      expect(lifelines.canUseSkip, isTrue);
    });

    test('each player has their own hints', () {
      final first = PlayerLifelines()..useSkip();
      final second = PlayerLifelines();
      expect(second.canUseSkip, isTrue);
      expect(first.canUseSkip, isFalse);
    });
  });
}
