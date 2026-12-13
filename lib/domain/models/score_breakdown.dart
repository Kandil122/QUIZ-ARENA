/// How the points of one answered question were made up.
///
/// Owner: Member B (see docs/GAME_RULES.md, section 1).
class ScoreBreakdown {
  const ScoreBreakdown({
    required this.base,
    required this.timeBonus,
    required this.streakBonus,
  });

  /// Points for the difficulty of the question.
  final int base;

  /// Extra points for answering quickly.
  final int timeBonus;

  /// Extra points for a run of correct answers.
  final int streakBonus;

  /// Everything added together.
  int get total => base + timeBonus + streakBonus;

  /// Used for wrong answers, timeouts and skipped questions.
  static const ScoreBreakdown zero = ScoreBreakdown(
    base: 0,
    timeBonus: 0,
    streakBonus: 0,
  );

  @override
  String toString() =>
      'ScoreBreakdown(base: $base, timeBonus: $timeBonus, '
      'streakBonus: $streakBonus, total: $total)';
}
