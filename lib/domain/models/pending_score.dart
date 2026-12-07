import 'game_mode.dart';
import 'match.dart';

/// Upload state of a [PendingScore]. Stored by [name] in
/// `pending_scores.status`.
enum PendingScoreStatus { pending, uploaded, failed }

/// A finished game waiting to be uploaded to the leaderboards. Owner:
/// Member C. Table: `pending_scores`.
///
/// [scoreId] is created **once** at match end and becomes the Firestore
/// document id `scores/{scoreId}`, so a retried upload is counted once.
class PendingScore {
  const PendingScore({
    required this.scoreId,
    required this.uid,
    required this.nickname,
    required this.mode,
    required this.points,
    required this.correct,
    required this.total,
    required this.weekId,
    required this.createdAt,
    this.matchId,
    this.categoryId,
    this.difficulty,
    this.attempts = 0,
    this.status = PendingScoreStatus.pending,
    this.lastAttemptAt,
    this.lastError,
  });

  /// The score of [match] for its owner. The caller creates [scoreId]
  /// (UUID v4) once and keeps it; [weekId] comes from the shared ISO week
  /// util (D-11).
  factory PendingScore.fromMatch(
    Match match, {
    required String scoreId,
    required String nickname,
    required String weekId,
  }) => PendingScore(
    scoreId: scoreId,
    matchId: match.id,
    uid: match.playerId,
    nickname: nickname,
    mode: match.mode,
    categoryId: match.categoryId,
    difficulty: match.difficulty,
    points: match.points,
    correct: match.correctCount,
    total: match.totalQuestions,
    weekId: weekId,
    createdAt: match.finishedAt,
  );

  factory PendingScore.fromMap(Map<String, Object?> map) => PendingScore(
    scoreId: map['score_id']! as String,
    matchId: map['match_id'] as String?,
    uid: map['uid']! as String,
    nickname: map['nickname']! as String,
    mode: GameMode.fromName(map['mode']! as String),
    categoryId: map['category_id'] as int?,
    difficulty: map['difficulty'] as String?,
    points: map['points']! as int,
    correct: map['correct']! as int,
    total: map['total']! as int,
    weekId: map['week_id']! as String,
    createdAt: _readTime(map['created_at'])!,
    attempts: map['attempts']! as int,
    status: PendingScoreStatus.values.byName(map['status']! as String),
    lastAttemptAt: _readTime(map['last_attempt_at']),
    lastError: map['last_error'] as String?,
  );

  final String scoreId;

  /// Null if the match was deleted from history before the upload.
  final String? matchId;
  final String uid;
  final String nickname;
  final GameMode mode;
  final int? categoryId;
  final String? difficulty;
  final int points;
  final int correct;
  final int total;

  /// ISO week, for example `2026-W50`.
  final String weekId;

  /// When the game finished on the phone (`playedAt` in Firestore).
  final DateTime createdAt;
  final int attempts;
  final PendingScoreStatus status;
  final DateTime? lastAttemptAt;
  final String? lastError;

  bool get isUploaded => status == PendingScoreStatus.uploaded;

  /// The `pending_scores` row. The AUTOINCREMENT `id` is left to SQLite.
  Map<String, Object?> toMap() => <String, Object?>{
    'score_id': scoreId,
    'match_id': matchId,
    'uid': uid,
    'nickname': nickname,
    'mode': mode.name,
    'category_id': categoryId,
    'difficulty': difficulty,
    'points': points,
    'correct': correct,
    'total': total,
    'week_id': weekId,
    'created_at': createdAt.millisecondsSinceEpoch,
    'attempts': attempts,
    'status': status.name,
    'last_attempt_at': lastAttemptAt?.millisecondsSinceEpoch,
    'last_error': lastError,
  };

  /// Fields of the Firestore `scores/{scoreId}` document (docs/FIRESTORE.md)
  /// except `createdAt`, which D writes with the server time. `playedAt` is
  /// a [DateTime]; Firestore stores it as a timestamp.
  Map<String, Object?> toJson() => <String, Object?>{
    'scoreId': scoreId,
    'uid': uid,
    'nickname': nickname,
    'matchId': matchId,
    'mode': mode.name,
    'points': points,
    'correct': correct,
    'total': total,
    'categoryId': categoryId,
    'difficulty': difficulty,
    'weekId': weekId,
    'playedAt': createdAt,
  };

  PendingScore copyWith({
    int? attempts,
    PendingScoreStatus? status,
    DateTime? lastAttemptAt,
    String? lastError,
    bool clearLastError = false,
  }) => PendingScore(
    scoreId: scoreId,
    matchId: matchId,
    uid: uid,
    nickname: nickname,
    mode: mode,
    categoryId: categoryId,
    difficulty: difficulty,
    points: points,
    correct: correct,
    total: total,
    weekId: weekId,
    createdAt: createdAt,
    attempts: attempts ?? this.attempts,
    status: status ?? this.status,
    lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
    lastError: clearLastError ? null : (lastError ?? this.lastError),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PendingScore &&
          other.scoreId == scoreId &&
          other.matchId == matchId &&
          other.uid == uid &&
          other.nickname == nickname &&
          other.mode == mode &&
          other.categoryId == categoryId &&
          other.difficulty == difficulty &&
          other.points == points &&
          other.correct == correct &&
          other.total == total &&
          other.weekId == weekId &&
          other.createdAt == createdAt &&
          other.attempts == attempts &&
          other.status == status &&
          other.lastAttemptAt == lastAttemptAt &&
          other.lastError == lastError;

  @override
  int get hashCode => Object.hash(
    scoreId,
    matchId,
    uid,
    nickname,
    mode,
    categoryId,
    difficulty,
    points,
    correct,
    total,
    weekId,
    createdAt,
    attempts,
    status,
    lastAttemptAt,
    lastError,
  );

  @override
  String toString() => 'PendingScore($scoreId, ${status.name})';
}

DateTime? _readTime(Object? value) => value == null
    ? null
    : DateTime.fromMillisecondsSinceEpoch(value as int, isUtc: true);
