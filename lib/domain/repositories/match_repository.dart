import '../models/match.dart';
import '../models/match_answer.dart';
import '../models/pending_score.dart';
import '../models/player.dart';
import '../models/profile_stats.dart';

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
  /// with pack and "any category" games (null id) last. Each entry carries
  /// the category name for chart labels when it is known.
  Future<List<CategoryAccuracy>> getAccuracyStats(String playerId);

  /// Games [playerId] finished in each of the last [weeks] calendar weeks
  /// (Monday to Sunday, local time), oldest first, ending with the week
  /// that holds [now] (default: the current time). Weeks without games are
  /// included with 0, so the list always has [weeks] entries.
  ///
  /// Throws `RangeError` if [weeks] is not between 1 and
  /// `WeeklyGames.maxWeeks`.
  Future<List<WeeklyGames>> getGamesPerWeek(
    String playerId, {
    int weeks = 8,
    DateTime? now,
  });

  /// Average time [playerId] takes to answer, over all their matches.
  /// Skipped questions are not counted; timeouts are.
  /// `AnswerTimeStats.empty` when they have not answered anything yet.
  Future<AnswerTimeStats> getAnswerTimeStats(String playerId);
}
