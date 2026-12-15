import 'dart:convert';

import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../domain/models/daily_challenge.dart';
import '../../remote/firebase/question_copy_codec.dart';
import 'storage_guard.dart';

/// Reads and writes the `daily_challenges` table. Owner: Member C (C-16).
///
/// One row per day: the day's shared question set as a JSON array of
/// `QuestionCopy` maps, so the daily challenge plays offline once loaded.
class DailyChallengeDao {
  DailyChallengeDao(this._db);

  final DatabaseExecutor _db;

  static const String table = 'daily_challenges';

  /// How many days are kept. Older sets are removed by [save].
  static const int keepDays = 7;

  /// The set stored for [date] (`yyyy-MM-dd`), or null.
  Future<DailyChallenge?> find(String date) => guardStorage(() async {
    final rows = await _db.query(
      table,
      where: 'date = ?',
      whereArgs: <Object>[date],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return DailyChallenge(
      date: row['date']! as String,
      questions: QuestionCopyCodec.listFrom(
        jsonDecode(row['questions']! as String),
      ),
      createdBy: row['created_by']! as String,
    );
  });

  /// Stores [challenge] and removes sets older than [keepDays] days before
  /// it. The set of a day never changes, so an existing row is kept
  /// (`ON CONFLICT DO NOTHING`).
  Future<void> save(DailyChallenge challenge, {required DateTime savedAt}) =>
      guardStorage(
        () => inTransaction(_db, (txn) async {
          await txn.rawInsert(
            'INSERT INTO $table (date, questions, created_by, saved_at) '
            'VALUES (?, ?, ?, ?) ON CONFLICT(date) DO NOTHING',
            <Object>[
              challenge.date,
              jsonEncode(
                challenge.questions.map(QuestionCopyCodec.toMap).toList(),
              ),
              challenge.createdBy,
              savedAt.millisecondsSinceEpoch,
            ],
          );
          // `yyyy-MM-dd` strings sort like the days they name.
          await txn.delete(
            table,
            where: 'date < ?',
            whereArgs: <Object>[_daysBefore(challenge.date, keepDays)],
          );
        }),
      );

  static String _daysBefore(String date, int days) {
    final day = DateTime.parse(date);
    return dailyChallengeDateId(DateTime(day.year, day.month, day.day - days));
  }
}
