import '../models/pending_score.dart';

/// Scores waiting to be uploaded to the leaderboards. Owner: Member C.
/// Used by: B (after a match), A (Home sync badge, A-12), C's sync service.
///
/// Backed by the `pending_scores` table. A score is identified by its
/// `scoreId`, which the leaderboard upload uses as an idempotency key, so
/// retrying never counts a score twice.
abstract class PendingScoreQueue {
  /// Adds [score] to the queue. Queuing the same `scoreId` again does
  /// nothing.
  Future<void> enqueue(PendingScore score);

  /// Scores not uploaded yet (status `pending` or `failed`), oldest first.
  Future<List<PendingScore>> pending();

  /// Marks the score as uploaded. Unknown ids are ignored.
  Future<void> markUploaded(String scoreId);

  /// Uploads every pending score in order. Each try increments `attempts`;
  /// a failed upload is kept with status `failed` and retried next time.
  /// Returns how many scores were uploaded by this call.
  Future<int> flush();

  /// Number of scores not uploaded yet. Emits the current value first,
  /// then on every change.
  Stream<int> watchPendingCount();
}
