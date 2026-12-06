/// One player's result on a challenge's question set. Owner: Member D.
///
/// `challenge_compare` (D-13) ranks results by [points], then [correct],
/// then the lower [timeTakenMs].
class GameResult {
  const GameResult({
    required this.uid,
    required this.nickname,
    required this.points,
    required this.correct,
    required this.total,
    required this.timeTakenMs,
    required this.completedAt,
  });

  final String uid;
  final String nickname;

  /// Total including time and streak bonuses.
  final int points;
  final int correct;
  final int total;

  /// Sum of all answer times.
  final int timeTakenMs;
  final DateTime completedAt;

  @override
  bool operator ==(Object other) =>
      other is GameResult &&
      other.uid == uid &&
      other.nickname == nickname &&
      other.points == points &&
      other.correct == correct &&
      other.total == total &&
      other.timeTakenMs == timeTakenMs &&
      other.completedAt == completedAt;

  @override
  int get hashCode => Object.hash(
    uid,
    nickname,
    points,
    correct,
    total,
    timeTakenMs,
    completedAt,
  );

  @override
  String toString() => 'GameResult($nickname, $points pts, $correct/$total)';
}
