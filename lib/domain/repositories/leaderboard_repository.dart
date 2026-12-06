import '../models/leaderboard_entry.dart';
import '../models/score_submission.dart';

/// Global and weekly leaderboards and the score upload. Owner: Member D.
///
/// Implemented with Firestore in D-10 (#58) and D-11 (#59).
abstract interface class LeaderboardRepository {
  /// Top players by total points, best first. Emits again on every change.
  Stream<List<LeaderboardEntry>> watchGlobal({int limit = 50});

  /// Each player's best single game in the ISO week [weekId]
  /// (e.g. `2026-W49`), best first.
  Stream<List<LeaderboardEntry>> watchWeekly(String weekId, {int limit = 50});

  /// Uploads one finished game. **Idempotent:** submitting the same
  /// `scoreId` again does nothing and still completes normally, so C's
  /// sync service can safely retry after a lost connection.
  ///
  /// A lower weekly score never replaces a higher one.
  Future<void> submitScore(ScoreSubmission score);
}
