import '../models/pending_score.dart';

/// Everything made offline that waits to be uploaded: finished games
/// (scores) and friend challenge attempts. Owner: Member C.
/// Used by: B (after a match), A (Home sync badge, A-12), C's SyncService.
///
/// Backed by the `pending_scores` table; each row has a
/// [PendingScoreKind]. A row is identified by its `scoreId` (the attemptId
/// for a challenge attempt), which the upload uses as an idempotency key,
/// so retrying never counts a score or an attempt twice.
abstract class PendingScoreQueue {
  /// Adds [score] to the queue. Queuing the same `scoreId` again does
  /// nothing.
  Future<void> enqueue(PendingScore score);

  /// Rows not uploaded yet (status `pending` or `failed`), oldest first.
  Future<List<PendingScore>> pending();

  /// Marks the row as uploaded. Unknown ids are ignored.
  Future<void> markUploaded(String scoreId);

  /// Uploads every waiting row in order. Each try increments `attempts`.
  /// A lost connection keeps the row as `failed`, stops the flush and the
  /// row is retried next time; an error about one row only (for example a
  /// missing profile) marks it `failed` and the flush goes on. Only one
  /// flush runs at a time. Returns how many rows this call uploaded.
  Future<int> flush();

  /// Number of rows not uploaded yet. Emits the current value first,
  /// then on every change.
  Stream<int> watchPendingCount();
}
