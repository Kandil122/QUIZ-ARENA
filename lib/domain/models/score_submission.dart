/// Which kind of game produced a score. Only these modes reach the
/// leaderboards: pass-and-play and custom-pack games are never uploaded
/// (docs/FIRESTORE.md, section 2.3 "What counts").
enum ScoreMode { solo, daily, challenge }

/// One finished game to upload to the leaderboards. Owner: Member D.
///
/// Built from C's `pending_scores` row. The [scoreId] is created once when
/// the game ends, which is what makes a retried upload count only once.
class ScoreSubmission {
  const ScoreSubmission({
    required this.scoreId,
    required this.uid,
    required this.nickname,
    required this.matchId,
    required this.mode,
    required this.points,
    required this.correct,
    required this.total,
    required this.weekId,
    required this.playedAt,
    this.categoryId,
    this.difficulty,
  });

  /// UUID v4, also the `scores/{scoreId}` document id.
  final String scoreId;
  final String uid;
  final String nickname;

  /// Local `matches.id`, for tracing.
  final String matchId;
  final ScoreMode mode;
  final int points;
  final int correct;
  final int total;
  final int? categoryId;

  /// `easy`, `medium` or `hard`.
  final String? difficulty;

  /// ISO week of the local date the game finished, e.g. `2026-W49`.
  final String weekId;

  /// When the game finished on the phone.
  final DateTime playedAt;

  @override
  String toString() => 'ScoreSubmission($scoreId, $points pts, $weekId)';
}
