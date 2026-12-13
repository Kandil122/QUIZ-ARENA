import '../../core/errors/app_exception.dart';
import '../../domain/models/pending_score.dart';
import '../../domain/models/score_submission.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/repositories/leaderboard_repository.dart';

/// Uploads one queued row. Must be idempotent on `scoreId`: the queue may
/// send the same row again after a lost connection. Owner: Member C.
typedef PendingUploader = Future<void> Function(PendingScore item);

/// What a flush does with a row whose upload threw.
enum UploadFailure {
  /// The connection or the server is down: keep the row as `failed` and
  /// stop the flush, so later rows keep their order and wait for the next
  /// trigger.
  retryLater,

  /// Only this row failed (for example a missing profile): keep it as
  /// `failed` and go on with the next row.
  skip,

  /// The server will never accept this row (a challenge already answered
  /// by another attempt, or deleted): settle it so it stops blocking the
  /// queue. It is stored as `uploaded` with the reason in `last_error`.
  rejected,
}

/// Sorts an upload error of [item] into an [UploadFailure].
UploadFailure classifyUploadFailure(PendingScore item, Object error) {
  final exception = AppException.fromError(error);
  if (item.kind == PendingScoreKind.challengeAttempt &&
      (exception is Conflict || exception is NoResults)) {
    return UploadFailure.rejected;
  }
  return switch (exception) {
    Network() ||
    Timeout() ||
    RateLimit() ||
    Server() ||
    Token() => UploadFailure.retryLater,
    _ => UploadFailure.skip,
  };
}

/// The real [PendingUploader]: scores go to D's
/// [LeaderboardRepository.submitScore] (idempotent on scoreId), challenge
/// attempts to [ChallengeRepository.submitAttempt] (idempotent on
/// attemptId).
class RemotePendingUploader {
  RemotePendingUploader({
    required LeaderboardRepository leaderboards,
    required ChallengeRepository challenges,
  }) : _leaderboards = leaderboards, // ignore: prefer_initializing_formals
       _challenges = challenges; // ignore: prefer_initializing_formals

  final LeaderboardRepository _leaderboards;
  final ChallengeRepository _challenges;

  Future<void> call(PendingScore item) {
    switch (item.kind) {
      case PendingScoreKind.score:
        return _leaderboards.submitScore(toScoreSubmission(item));
      case PendingScoreKind.challengeAttempt:
        final challengeId = item.challengeId;
        if (challengeId == null) {
          throw const Validation('This challenge attempt has no challenge.');
        }
        return _challenges.submitAttempt(
          challengeId: challengeId,
          attemptId: item.scoreId,
          result: item.toGameResult(),
        );
    }
  }

  /// D's upload model for a [PendingScoreKind.score] row.
  static ScoreSubmission toScoreSubmission(PendingScore score) =>
      ScoreSubmission(
        scoreId: score.scoreId,
        uid: score.uid,
        nickname: score.nickname,
        // Empty when the match was deleted from history before the upload.
        matchId: score.matchId ?? '',
        mode: ScoreMode.values.byName(score.mode.name),
        points: score.points,
        correct: score.correct,
        total: score.total,
        categoryId: score.categoryId,
        difficulty: score.difficulty,
        weekId: score.weekId,
        playedAt: score.createdAt,
      );
}
