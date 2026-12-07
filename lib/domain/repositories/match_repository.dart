import '../models/match.dart';
import '../models/match_answer.dart';
import '../models/pending_score.dart';
import '../models/player.dart';

/// Local match history. Owner: Member C.
/// Used by: B (Results, B-10) and D (Profile history and charts).
///
/// Backed by the `matches` and `match_answers` tables. Errors are thrown as
/// `Storage` exceptions.
abstract class MatchRepository {
  /// Saves [match] with all its [answers] in **one** transaction. When
  /// [pendingScore] is given it is queued in the same transaction, so a
  /// saved match and its leaderboard upload can never get out of step.
  ///
  /// [players] are everyone who played (the owner first); they are inserted
  /// or updated in the same transaction. Every answer's player must be in
  /// the list, or `Validation` is thrown.
  ///
  /// Pass a [pendingScore] only for a registered (non-guest) player whose
  /// game counts for the leaderboard (`match.mode.countsForLeaderboard`).
  /// Build it with `PendingScore.fromMatch`.
  ///
  /// Throws `Conflict` if a match with the same id was already saved.
  Future<void> saveMatch(
    Match match,
    List<MatchAnswer> answers, {
    required List<Player> players,
    PendingScore? pendingScore,
  });

  /// Matches of [playerId], newest first. Use [offset] to page.
  Future<List<Match>> getHistory(
    String playerId, {
    int limit = 20,
    int offset = 0,
  });

  /// The match with every answer, or null if there is none with that id.
  Future<MatchDetail?> getMatchDetail(String matchId);

  /// Accuracy of [playerId] per category, from their answers in all
  /// matches. Skipped questions are not counted. Sorted by category id,
  /// with pack and "any category" games (null id) last.
  Future<List<CategoryAccuracy>> getAccuracyStats(String playerId);
}
