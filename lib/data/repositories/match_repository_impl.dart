import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/match.dart';
import '../../domain/models/match_answer.dart';
import '../../domain/models/pending_score.dart';
import '../../domain/models/player.dart';
import '../../domain/models/profile_stats.dart';
import '../../domain/repositories/match_repository.dart';
import '../local/app_database.dart';
import '../local/daos/match_answer_dao.dart';
import '../local/daos/match_dao.dart';
import '../local/daos/player_dao.dart';
import '../local/daos/storage_guard.dart';

/// [MatchRepository] on SQLite. Owner: Member C (C-08, #41).
/// Used by B (Results, B-10) and D (Profile history and charts).
///
/// * [saveMatch] writes the players, the match, its answers and the pending
///   score in **one** transaction: if any step fails, nothing is saved.
/// * [getHistory] is two queries per page (matches, then every player's
///   totals for that page), served by `idx_matches_player_finished` and
///   `idx_match_answers_match_id`.
/// * Every call goes through [AppDatabase.run], so a background close
///   (C-10) waits for a save in progress instead of cutting it off.
/// * Errors are thrown as `Validation`, `Conflict` or `Storage`.
/// * [onPendingScoreSaved] runs after a save that queued a pending score
///   has committed (C-11): DI wires it to refresh the Home badge count and
///   to `SyncService.onMatchSaved`.
class MatchRepositoryImpl implements MatchRepository {
  MatchRepositoryImpl(this._appDatabase, {this.onPendingScoreSaved});

  final AppDatabase _appDatabase;

  /// Called after the transaction that queued [PendingScore] committed.
  final void Function(PendingScore score)? onPendingScoreSaved;

  @override
  Future<void> saveMatch(
    Match match,
    List<MatchAnswer> answers, {
    required List<Player> players,
    PendingScore? pendingScore,
  }) async {
    _validate(match, answers, players, pendingScore);

    // Save answers by question, then in player order, so ids (and so
    // getMatchDetail and Match.players) follow the order of [players].
    final playerOrder = <String, int>{
      for (var i = 0; i < players.length; i++) players[i].id: i,
    };
    final ordered = <MatchAnswer>[...answers]
      ..sort((a, b) {
        final byIndex = a.questionIndex.compareTo(b.questionIndex);
        if (byIndex != 0) return byIndex;
        return playerOrder[a.playerId]!.compareTo(playerOrder[b.playerId]!);
      });

    await guardStorage(
      () => _appDatabase.run(
        (db) => db.transaction((txn) async {
          await PlayerDao(txn).upsertAll(players);
          await MatchDao(txn).insert(match);
          await MatchAnswerDao(txn).insertAll(ordered);
          if (pendingScore != null) {
            await _enqueue(txn, pendingScore);
          }
        }),
      ),
    );
    if (pendingScore != null) onPendingScoreSaved?.call(pendingScore);
  }

  @override
  Future<List<Match>> getHistory(
    String playerId, {
    int limit = 20,
    int offset = 0,
  }) async {
    if (limit <= 0) return const <Match>[];
    return _appDatabase.run((db) async {
      final page = await MatchDao(db)
          .getHistory(playerId, limit: limit, offset: offset < 0 ? 0 : offset);
      final scores = await MatchDao(db)
          .playerScoresFor(page.map((m) => m.id).toList());
      return page.map((m) => m.copyWith(players: scores[m.id])).toList();
    });
  }

  @override
  Future<MatchDetail?> getMatchDetail(String matchId) =>
      _appDatabase.run((db) async {
        final matches = MatchDao(db);
        final match = await matches.findById(matchId);
        if (match == null) return null;
        final players = await matches.playerScores(matchId);
        final answers = await MatchAnswerDao(db).getForMatch(matchId);
        return MatchDetail(
          match: match.copyWith(players: players),
          answers: answers,
        );
      });

  @override
  Future<List<CategoryAccuracy>> getAccuracyStats(String playerId) =>
      _appDatabase.run((db) => MatchAnswerDao(db).accuracyByCategory(playerId));

  @override
  Future<List<WeeklyGames>> getGamesPerWeek(
    String playerId, {
    int weeks = 8,
    DateTime? now,
  }) {
    final boundaries = WeeklyGames.boundaries(now ?? DateTime.now(), weeks);
    return _appDatabase.run(
      (db) => MatchDao(db).gamesPerWeek(playerId, boundaries),
    );
  }

  @override
  Future<AnswerTimeStats> getAnswerTimeStats(String playerId) =>
      _appDatabase.run((db) => MatchAnswerDao(db).answerTime(playerId));

  /// Same rule as `PendingScoreQueue.enqueue`: a `score_id` that is already
  /// queued is left as it is. `ON CONFLICT(score_id) DO NOTHING` is used
  /// instead of `INSERT OR IGNORE`, which would also silently drop a row
  /// that breaks a CHECK or NOT NULL constraint instead of failing the save.
  static Future<void> _enqueue(DatabaseExecutor txn, PendingScore score) {
    final row = score.toMap();
    return txn.rawInsert(
      'INSERT INTO pending_scores (${row.keys.join(', ')}) '
      'VALUES (${List.filled(row.length, '?').join(', ')}) '
      'ON CONFLICT(score_id) DO NOTHING',
      row.values.toList(),
    );
  }

  /// Checks the rules of [MatchRepository.saveMatch] before touching the
  /// database, so a bad call fails with a clear `Validation` message.
  static void _validate(
    Match match,
    List<MatchAnswer> answers,
    List<Player> players,
    PendingScore? pendingScore,
  ) {
    final playerIds = players.map((p) => p.id).toSet();
    if (playerIds.length != players.length) {
      throw const Validation('A player is listed twice.');
    }
    if (!playerIds.contains(match.playerId)) {
      throw const Validation('The match owner must be in the players list.');
    }
    for (final answer in answers) {
      if (answer.matchId != match.id) {
        throw const Validation('An answer belongs to another match.');
      }
      if (!playerIds.contains(answer.playerId)) {
        throw const Validation('An answer is from a player not in the list.');
      }
      if (answer.questionIndex >= match.totalQuestions) {
        throw const Validation('An answer is past the last question.');
      }
    }
    if (pendingScore == null) return;
    if (pendingScore.matchId != match.id ||
        pendingScore.uid != match.playerId) {
      throw const Validation('The pending score is not for this match.');
    }
    if (!match.mode.countsForLeaderboard) {
      throw const Validation('This game mode is not uploaded.');
    }
    final owner = players.firstWhere((p) => p.id == match.playerId);
    if (owner.isGuest) {
      throw const Validation('Guest scores are not uploaded.');
    }
  }
}
