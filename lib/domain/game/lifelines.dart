import 'dart:math';

/// The two hints of the game (see docs/GAME_RULES.md, section 2).
///
/// Pure Dart, no Flutter imports. Owner: Member B.
class Lifelines {
  /// Picks the two wrong options that 50/50 removes.
  ///
  /// Returns two different indexes, sorted, and never [correctIndex].
  /// Pass a seeded [random] in tests to get repeatable results.
  static List<int> fiftyFifty({
    required int correctIndex,
    required int optionCount,
    Random? random,
  }) {
    if (optionCount < 3) {
      throw ArgumentError.value(
        optionCount,
        'optionCount',
        'need at least 3 options to remove two wrong ones',
      );
    }
    if (correctIndex < 0 || correctIndex >= optionCount) {
      throw ArgumentError.value(
        correctIndex,
        'correctIndex',
        'must be a valid option index',
      );
    }
    // Every index except the correct one is a wrong option.
    final wrong = <int>[];
    for (var i = 0; i < optionCount; i++) {
      if (i != correctIndex) wrong.add(i);
    }
    // Mix them, take the first two, and put those two in order.
    wrong.shuffle(random ?? Random());
    final hidden = wrong.take(2).toList();
    hidden.sort();
    return hidden;
  }
}

/// How many hints one player still has. Each hint can be used once per game.
class PlayerLifelines {
  int _fiftyFiftyLeft = 1;
  int _skipLeft = 1;

  int get fiftyFiftyLeft => _fiftyFiftyLeft;
  int get skipLeft => _skipLeft;

  bool get canUseFiftyFifty => _fiftyFiftyLeft > 0;
  bool get canUseSkip => _skipLeft > 0;

  /// Uses up the 50/50 hint, or throws if it was already used.
  void useFiftyFifty() {
    if (!canUseFiftyFifty) {
      throw StateError('50/50 was already used');
    }
    _fiftyFiftyLeft--;
  }

  /// Uses up the skip hint, or throws if it was already used.
  void useSkip() {
    if (!canUseSkip) {
      throw StateError('Skip was already used');
    }
    _skipLeft--;
  }
}
