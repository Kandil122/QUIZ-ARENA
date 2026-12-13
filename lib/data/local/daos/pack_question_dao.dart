import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../domain/models/question_pack.dart';
import 'storage_guard.dart';

/// Reads and writes the `pack_questions` table. Owner: Member C (C-07, #40).
///
/// Questions belong to a pack: deleting the pack deletes them
/// (ON DELETE CASCADE). `(pack_id, position)` is UNIQUE, which also keeps
/// loading a pack in order cheap.
class PackQuestionDao {
  PackQuestionDao(this._db);

  final DatabaseExecutor _db;

  static const String table = 'pack_questions';

  /// Questions of pack [packId] ordered by position.
  Future<List<PackQuestion>> getForPack(String packId) =>
      guardStorage(() async {
        final rows = await _db.query(
          table,
          where: 'pack_id = ?',
          whereArgs: <Object>[packId],
          orderBy: 'position',
        );
        return rows.map(PackQuestion.fromMap).toList();
      });

  /// Questions of every pack in [packIds], grouped by pack id and ordered
  /// by position. One query instead of one per pack.
  Future<Map<String, List<PackQuestion>>> getForPacks(List<String> packIds) =>
      guardStorage(() async {
        final grouped = <String, List<PackQuestion>>{
          for (final id in packIds) id: <PackQuestion>[],
        };
        if (packIds.isEmpty) return grouped;
        final rows = await _db.query(
          table,
          where: 'pack_id IN (${List.filled(packIds.length, '?').join(', ')})',
          whereArgs: packIds,
          orderBy: 'pack_id, position',
        );
        for (final row in rows) {
          final question = PackQuestion.fromMap(row);
          grouped[question.packId]!.add(question);
        }
        return grouped;
      });

  /// Replaces every question of pack [packId] with [questions], in one
  /// transaction. Positions are rewritten as 0, 1, 2… in list order, and
  /// every question's `packId` is set to [packId].
  Future<void> replaceForPack(String packId, List<PackQuestion> questions) =>
      guardStorage(
        () => inTransaction(_db, (txn) async {
          await txn.delete(
            table,
            where: 'pack_id = ?',
            whereArgs: <Object>[packId],
          );
          final batch = txn.batch();
          for (var i = 0; i < questions.length; i++) {
            batch.insert(
              table,
              questions[i].copyWith(packId: packId, position: i).toMap(),
            );
          }
          await batch.commit(noResult: true);
        }),
      );

  /// How many questions pack [packId] has.
  Future<int> countForPack(String packId) => guardStorage(() async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM $table WHERE pack_id = ?',
      <Object>[packId],
    );
    return rows.first['n']! as int;
  });
}
