import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../domain/models/match.dart';
import '../../../domain/models/match_answer.dart';
import '../../../domain/models/profile_stats.dart';
import 'storage_guard.dart';

/// Reads and writes the `match_answers` table. Owner: Member C (C-07, #40).
///
/// Answers belong to a match: insert the match first, and deleting the match
/// deletes its answers (ON DELETE CASCADE). Takes a [DatabaseExecutor] so
/// C-08 can use it inside the `saveMatch` transaction.
class MatchAnswerDao {
  MatchAnswerDao(this._db);

  final DatabaseExecutor _db;

  static const String table = 'match_answers';

  /// Inserts [answers] in one batch. Throws `Conflict` when the same player
  /// already answered the same question index in that match.
  Future<void> insertAll(List<MatchAnswer> answers) => guardStorage(() async {
    if (answers.isEmpty) return;
    final batch = _db.batch();
    for (final answer in answers) {
      batch.insert(table, answer.toMap());
    }
    await batch.commit(noResult: true);
  });

  /// Answers of match [matchId], ordered by question index, then in the
  /// order they were saved. Served by `idx_match_answers_match_id`.
  Future<List<MatchAnswer>> getForMatch(String matchId) =>
      guardStorage(() async {
        final rows = await _db.query(
          table,
          where: 'match_id = ?',
          whereArgs: <Object>[matchId],
          orderBy: 'question_index, id',
        );
        return rows.map(MatchAnswer.fromMap).toList();
      });

  /// How many answers match [matchId] has.
  Future<int> countForMatch(String matchId) => guardStorage(() async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM $table WHERE match_id = ?',
      <Object>[matchId],
    );
    return rows.first['n']! as int;
  });

  /// Accuracy per category, one row per category (C-14). Seeks
  /// `idx_match_answers_player_stats` on `player_id = ? AND skipped = 0`,
  /// then each match by primary key and each category name by primary key:
  /// no table is scanned and the question snapshots are never read.
  static const String accuracyByCategorySql = '''
SELECT m.category_id     AS category_id,
       c.name            AS category_name,
       COUNT(*)          AS answered,
       SUM(a.is_correct) AS correct
FROM match_answers a
JOIN matches m ON m.id = a.match_id
LEFT JOIN categories c ON c.id = m.category_id
WHERE a.player_id = ? AND a.skipped = 0
GROUP BY m.category_id
ORDER BY m.category_id IS NULL, m.category_id''';

  /// Average answer time over the same answers as [accuracyByCategory]
  /// (C-14). Answered from the covering index alone.
  static const String answerTimeSql = '''
SELECT COUNT(*)           AS answered,
       AVG(time_taken_ms) AS average_ms
FROM match_answers
WHERE player_id = ? AND skipped = 0''';

  /// Accuracy of [playerId] per category over all their matches, in one
  /// query. Skipped questions are not counted. Sorted by category id, with
  /// pack and "any category" games (null id) last. Each row carries the
  /// category name when the category is in the local `categories` table.
  Future<List<CategoryAccuracy>> accuracyByCategory(String playerId) =>
      guardStorage(() async {
        final rows = await _db.rawQuery(accuracyByCategorySql, <Object>[
          playerId,
        ]);
        return rows
            .map(
              (row) => CategoryAccuracy(
                categoryId: row['category_id'] as int?,
                categoryName: row['category_name'] as String?,
                answered: row['answered']! as int,
                correct: row['correct']! as int,
              ),
            )
            .toList();
      });

  /// Average time [playerId] takes to answer, over every match, in one
  /// query. Skipped questions are not counted; timeouts are.
  Future<AnswerTimeStats> answerTime(String playerId) => guardStorage(() async {
    final row = (await _db.rawQuery(answerTimeSql, <Object>[playerId])).single;
    final answered = row['answered']! as int;
    if (answered == 0) return AnswerTimeStats.empty;
    return AnswerTimeStats(
      answered: answered,
      averageMs: (row['average_ms']! as num).toDouble(),
    );
  });
}
