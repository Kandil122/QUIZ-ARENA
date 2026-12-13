import '../models/score_breakdown.dart';

/// What happened to one question.
enum AnswerOutcome { correct, wrong, timeout, skipped }

/// Scoring rules from docs/GAME_RULES.md. Pure Dart, no Flutter imports.
///
/// Owner: Member B.
class Scoring {
  // Base points per difficulty.
  static const int easyPoints = 10;
  static const int mediumPoints = 20;
  static const int hardPoints = 30;

  // Streak bonus: +2 for every correct answer in a row, at most +10.
  static const int streakStep = 2;
  static const int maxStreakBonus = 10;

  /// Base points for a difficulty word as the Open Trivia DB sends it
  /// ('easy', 'medium' or 'hard').
  static int basePointsFor(String difficulty) {
    switch (difficulty) {
      case 'easy':
        return easyPoints;
      case 'medium':
        return mediumPoints;
      case 'hard':
        return hardPoints;
    }
    throw ArgumentError.value(difficulty, 'difficulty', 'unknown difficulty');
  }

  /// Time bonus = ceil(base * timeLeft / totalTime * 0.5).
  ///
  /// It is calculated with whole milliseconds so there are no rounding
  /// surprises: ceil(base * left / (2 * total)).
  static int timeBonusFor({
    required int basePoints,
    required Duration timeLeft,
    required Duration totalTime,
  }) {
    if (totalTime <= Duration.zero) {
      throw ArgumentError.value(totalTime, 'totalTime', 'must be positive');
    }
    // Keep timeLeft between 0 and totalTime.
    var leftMs = timeLeft.inMilliseconds;
    if (leftMs < 0) leftMs = 0;
    if (leftMs > totalTime.inMilliseconds) leftMs = totalTime.inMilliseconds;

    final numerator = basePoints * leftMs;
    final denominator = 2 * totalTime.inMilliseconds;
    // Divide and round up (2.1 becomes 3).
    return (numerator / denominator).ceil();
  }

  /// Streak bonus = min(2 * streakBefore, 10).
  /// [streakBefore] is the number of correct answers in a row BEFORE this one.
  static int streakBonusFor(int streakBefore) {
    if (streakBefore < 0) {
      throw ArgumentError.value(streakBefore, 'streakBefore', 'cannot be < 0');
    }
    final bonus = streakStep * streakBefore;
    return bonus > maxStreakBonus ? maxStreakBonus : bonus;
  }

  /// Points for a CORRECT answer. Wrong answers, timeouts and skipped
  /// questions give [ScoreBreakdown.zero], so they do not need this method.
  static ScoreBreakdown scoreCorrectAnswer({
    required String difficulty,
    required Duration timeLeft,
    required Duration totalTime,
    required int streakBefore,
  }) {
    final base = basePointsFor(difficulty);
    return ScoreBreakdown(
      base: base,
      timeBonus: timeBonusFor(
        basePoints: base,
        timeLeft: timeLeft,
        totalTime: totalTime,
      ),
      streakBonus: streakBonusFor(streakBefore),
    );
  }

  /// The streak after a question:
  /// correct -> +1, wrong or timeout -> back to 0, skipped -> unchanged.
  static int nextStreak(int streak, AnswerOutcome outcome) {
    switch (outcome) {
      case AnswerOutcome.correct:
        return streak + 1;
      case AnswerOutcome.wrong:
      case AnswerOutcome.timeout:
        return 0;
      case AnswerOutcome.skipped:
        return streak;
    }
  }
}
