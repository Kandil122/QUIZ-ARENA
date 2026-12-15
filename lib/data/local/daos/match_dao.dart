import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../domain/models/game_mode.dart';
import '../../../domain/models/match.dart';
import '../../../domain/models/profile_stats.dart';
import 'storage_guard.dart';

/// Reads and writes the `matches` table. Owner: Member C (C-07, #40).
///
/// Takes a [DatabaseExecutor], so the same DAO works on the database or
/// inside a repository transaction: C-08 saves a match, its answers and its
/// pending score with `MatchDao(txn)` and `MatchAnswerDao(txn)`.
///
/// Deleting a match deletes its `match_answers` (ON DELETE CASCADE) and sets
/// `pending_scores.match_id` to null, so an unsent score is never lost.
class MatchDao {
  MatchDao(this._db);

  final DatabaseExecutor _db;

  static const String table = 'matches';

  /// Inserts [match]. Its `players` list is not a column and is ignored.
  /// Throws `Conflict` when a match with the same id is already saved.
  Future<void> insert(Match match) => guardStorage(() async {
    await _db.insert(table, match.toMap());
  });

  /// The match with [id] without its player totals, or null.
  /// Use [playerScores] to fill `Match.players`.
  Future<Match?> findById(String id) => guardStorage(() async {
    final rows = await _db.query(
      table,
      where: 'id = ?',
      whereArgs: <Object>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : Match.fromMap(rows.first);
  });

  /// Matches of [playerId], newest first, [limit] at a time from [offset].
  /// Served by `idx_matches_player_finished`.
  Future<List<Match>> getHistory(
    String playerId, {
    int limit = 20,
    int offset = 0,
  }) => guardStorage(() async {
    final rows = await _db.query(
      table,
      where: 'player_id = ?',
      whereArgs: <Object>[playerId],
      orderBy: 'finished_at DESC, id',
      limit: limit,
      offset: offset,
    );
    return rows.map(Match.fromMap).toList();
  });

  /// How many matches [playerId] has saved.
  Future<int> countForPlayer(String playerId) => guardStorage(() async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM $table WHERE player_id = ?',
      <Object>[playerId],
    );
    return rows.first['n']! as int;
  });

  /// Games per week (C-14). [weeks] is the number of weeks; the SQL has
  /// one `(?, ?)` pair per week. Every week is a range seek on
  /// `idx_matches_player_finished (player_id = ? AND finished_at >= ? AND
  /// finished_at < ?)`, and `COUNT(m.finished_at)` keeps it covered by
  /// that index, so no match row is loaded.
  static String gamesPerWeekSql(int weeks) =>
      '''
WITH weeks(week_start, week_end) AS (
  VALUES ${List.filled(weeks, '(?, ?)').join(', ')}
)
SELECT w.week_start         AS week_start,
       COUNT(m.finished_at) AS games
FROM weeks w
LEFT JOIN $table m
  ON m.player_id = ?
 AND m.finished_at >= w.week_start
 AND m.finished_at <  w.week_end
GROUP BY w.week_start
ORDER BY w.week_start''';

  /// How many matches [playerId] finished in each week between
  /// consecutive [boundaries] (build them with `WeeklyGames.boundaries`),
  /// oldest first, in one query. Weeks without games are returned with 0.
  Future<List<WeeklyGames>> gamesPerWeek(
    String playerId,
    List<DateTime> boundaries,
  ) => guardStorage(() async {
    if (boundaries.length < 2) return const <WeeklyGames>[];
    final weeks = boundaries.length - 1;
    final rows = await _db.rawQuery(gamesPerWeekSql(weeks), <Object>[
      for (var i = 0; i < weeks; i++) ...<int>[
        boundaries[i].millisecondsSinceEpoch,
        boundaries[i + 1].millisecondsSinceEpoch,
      ],
      playerId,
    ]);
    return <WeeklyGames>[
      for (var i = 0; i < weeks; i++)
        WeeklyGames(weekStart: boundaries[i], games: rows[i]['games']! as int),
    ];
  });

  /// Every player's totals in match [matchId], built from `match_answers`,
  /// in the order the players first appear in the answers (the owner first
  /// when C-08 saves them that way).
  Future<List<MatchPlayerScore>> playerScores(String matchId) async =>
      (await playerScoresFor(<String>[matchId]))[matchId]!;

  /// [playerScores] for several matches in one query, keyed by match id.
  /// Every id in [matchIds] is a key; a match without answers maps to an
  /// empty list. Used to fill a history page without one query per match.
  Future<Map<String, List<MatchPlayerScore>>> playerScoresFor(
    List<String> matchIds,
  ) => guardStorage(() async {
    final scores = <String, List<MatchPlayerScore>>{
      for (final id in matchIds) id: <MatchPlayerScore>[],
    };
    if (matchIds.isEmpty) return scores;
    final rows = await _db.rawQuery('''
SELECT a.match_id             AS match_id,
       a.player_id            AS player_id,
       p.nickname             AS nickname,
       SUM(a.points)          AS points,
       SUM(a.is_correct)      AS correct
FROM match_answers a
JOIN players p ON p.id = a.player_id
WHERE a.match_id IN (${List.filled(matchIds.length, '?').join(', ')})
GROUP BY a.match_id, a.player_id
ORDER BY a.match_id, MIN(a.id)''', matchIds);
    for (final row in rows) {
      scores[row['match_id']! as String]!.add(
        MatchPlayerScore(
          playerId: row['player_id']! as String,
          nickname: row['nickname']! as String,
          points: row['points']! as int,
          correct: row['correct']! as int,
        ),
      );
    }
    return scores;
  });

  /// Deletes match [id] and, by cascade, its answers. Returns whether a row
  /// was removed.
  Future<bool> delete(String id) => guardStorage(() async {
    final count = await _db.delete(
      table,
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
    return count > 0;
  });

  /// Whether [playerId] has a match of [mode] that started in
  /// [from, to) (C-16: the daily challenge was played today). The
  /// `player_id` prefix of `idx_matches_player_finished` narrows the scan
  /// to this player's matches.
  Future<bool> hasStartedBetween(
    String playerId,
    GameMode mode, {
    required DateTime from,
    required DateTime to,
  }) => guardStorage(() async {
    final rows = await _db.rawQuery(
      'SELECT 1 FROM $table WHERE player_id = ? AND mode = ? '
      'AND started_at >= ? AND started_at < ? LIMIT 1',
      <Object>[
        playerId,
        mode.name,
        from.millisecondsSinceEpoch,
        to.millisecondsSinceEpoch,
      ],
    );
    return rows.isNotEmpty;
  });
}
