import 'dart:convert';

import 'game_mode.dart';
import 'game_result.dart';
import 'match.dart';

/// Upload state of a [PendingScore]. Stored by [name] in
/// `pending_scores.status`.
enum PendingScoreStatus { pending, uploaded, failed }

/// What a [PendingScore] row uploads. Stored by [dbValue] in
/// `pending_scores.kind` (schema v2, C-11).
enum PendingScoreKind {
  /// A finished game for the leaderboards (D's `submitScore`).
  score('score'),

  /// A friend challenge played offline (D's `submitAttempt`). The row's
  /// `scoreId` is the attemptId and its payload holds the challengeId.
  challengeAttempt('challenge_attempt');

  const PendingScoreKind(this.dbValue);

  final String dbValue;

  static PendingScoreKind fromDb(String? value) => value == null
      ? PendingScoreKind.score
      : PendingScoreKind.values.firstWhere((kind) => kind.dbValue == value);
}

/// Something made offline that waits to be uploaded. Owner: Member C.
/// Table: `pending_scores`.
///
/// * [PendingScoreKind.score]: a finished game. [scoreId] is created
///   **once** at match end and becomes the Firestore document id
///   `scores/{scoreId}`, so a retried upload is counted once.
/// * [PendingScoreKind.challengeAttempt]: a friend challenge finished
///   offline. [scoreId] is the attemptId, created once at finish; D's
///   `submitAttempt` accepts the same attemptId again as a retry.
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
    this.kind = PendingScoreKind.score,
    this.payload = const <String, Object?>{},
  });

  /// A challenge attempt to upload with `submitAttempt`. The caller creates
  /// [attemptId] (UUID v4) once when the attempt finishes and keeps it.
  factory PendingScore.challengeAttempt({
    required String attemptId,
    required String challengeId,
    required GameResult result,
    required String weekId,
    String? matchId,
  }) => PendingScore(
    scoreId: attemptId,
    kind: PendingScoreKind.challengeAttempt,
    matchId: matchId,
    uid: result.uid,
    nickname: result.nickname,
    mode: GameMode.challenge,
    points: result.points,
    correct: result.correct,
    total: result.total,
    weekId: weekId,
    createdAt: result.completedAt,
    payload: <String, Object?>{
      challengeIdKey: challengeId,
      timeTakenMsKey: result.timeTakenMs,
    },
  );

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
    kind: PendingScoreKind.fromDb(map['kind'] as String?),
    payload: _readPayload(map['payload'] as String?),
  );

  /// Payload keys of a [PendingScoreKind.challengeAttempt].
  static const String challengeIdKey = 'challengeId';
  static const String timeTakenMsKey = 'timeTakenMs';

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
  final PendingScoreKind kind;

  /// Extra fields of the [kind], stored as JSON in `pending_scores.payload`.
  /// Empty for a [PendingScoreKind.score].
  final Map<String, Object?> payload;

  /// The challenge of a [PendingScoreKind.challengeAttempt], else null.
  String? get challengeId => payload[challengeIdKey] as String?;

  /// The attempt as D's [GameResult]. Only for a
  /// [PendingScoreKind.challengeAttempt].
  GameResult toGameResult() => GameResult(
    uid: uid,
    nickname: nickname,
    points: points,
    correct: correct,
    total: total,
    timeTakenMs: (payload[timeTakenMsKey] as num?)?.toInt() ?? 0,
    completedAt: createdAt,
  );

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
    'kind': kind.dbValue,
    'payload': payload.isEmpty ? null : jsonEncode(payload),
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
    kind: kind,
    payload: payload,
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
          other.lastError == lastError &&
          other.kind == kind &&
          jsonEncode(other.payload) == jsonEncode(payload);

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
    kind,
    jsonEncode(payload),
  );

  @override
  String toString() => 'PendingScore(${kind.dbValue} $scoreId, ${status.name})';
}

DateTime? _readTime(Object? value) => value == null
    ? null
    : DateTime.fromMillisecondsSinceEpoch(value as int, isUtc: true);

Map<String, Object?> _readPayload(String? json) => json == null
    ? const <String, Object?>{}
    : (jsonDecode(json) as Map<String, Object?>);
