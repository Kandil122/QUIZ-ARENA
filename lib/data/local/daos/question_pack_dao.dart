import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../domain/models/question_pack.dart';
import 'pack_question_dao.dart';
import 'storage_guard.dart';

/// Reads and writes `question_packs`, loading each pack with its
/// `pack_questions`. Owner: Member C (C-07, #40). Used by C-12/C-13's
/// `PackRepository`.
///
/// Deleting a pack deletes its questions (ON DELETE CASCADE) and sets
/// `matches.pack_id` to null; match history keeps its answer snapshots.
class QuestionPackDao {
  QuestionPackDao(this._db) : _questions = PackQuestionDao(_db);

  final DatabaseExecutor _db;
  final PackQuestionDao _questions;

  static const String table = 'question_packs';

  /// Inserts [pack] and its questions in one transaction. Throws `Conflict`
  /// when the id or share code is already used.
  Future<void> insert(QuestionPack pack) => guardStorage(
    () => inTransaction(_db, (txn) async {
      await txn.insert(table, pack.toMap());
      await PackQuestionDao(txn).replaceForPack(pack.id, pack.questions);
    }),
  );

  /// Updates the pack row and replaces all its questions in one
  /// transaction. `created_at` and `author_uid` are kept. Returns false (and
  /// changes nothing) when no pack has that id.
  Future<bool> update(QuestionPack pack) => guardStorage(
    () => inTransaction(_db, (txn) async {
      final count = await txn.update(
        table,
        <String, Object?>{
          'title': pack.title,
          'description': pack.description,
          'share_code': pack.shareCode,
          'is_imported': pack.isImported ? 1 : 0,
          'updated_at': pack.updatedAt.millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: <Object>[pack.id],
      );
      if (count == 0) return false;
      await PackQuestionDao(txn).replaceForPack(pack.id, pack.questions);
      return true;
    }),
  );

  /// The pack with [id] and its questions, or null.
  Future<QuestionPack?> findById(String id) => guardStorage(() async {
    final rows = await _db.query(
      table,
      where: 'id = ?',
      whereArgs: <Object>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return QuestionPack.fromMap(
      rows.first,
      questions: await _questions.getForPack(id),
    );
  });

  /// The pack saved with share [code] (case-sensitive), or null.
  Future<QuestionPack?> findByShareCode(String code) => guardStorage(() async {
    final rows = await _db.query(
      table,
      columns: <String>['id'],
      where: 'share_code = ?',
      whereArgs: <Object>[code],
      limit: 1,
    );
    return rows.isEmpty ? null : findById(rows.first['id']! as String);
  });

  /// All packs with their questions, most recently updated first. Uses two
  /// queries in total, whatever the number of packs.
  Future<List<QuestionPack>> getAll() => guardStorage(() async {
    final rows = await _db.query(table, orderBy: 'updated_at DESC, id');
    final ids = rows.map((row) => row['id']! as String).toList();
    final questions = await _questions.getForPacks(ids);
    return rows
        .map(
          (row) => QuestionPack.fromMap(
            row,
            questions: questions[row['id']! as String]!,
          ),
        )
        .toList();
  });

  /// Saves [code] as the share code of pack [id] and bumps `updated_at` to
  /// [updatedAt]. Returns false when no pack has that id; throws `Conflict`
  /// when another pack already uses the code.
  Future<bool> setShareCode(
    String id,
    String code, {
    required DateTime updatedAt,
  }) => guardStorage(() async {
    final count = await _db.update(
      table,
      <String, Object?>{
        'share_code': code,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
    return count > 0;
  });

  /// Deletes pack [id] and, by cascade, its questions. Returns whether a row
  /// was removed.
  Future<bool> delete(String id) => guardStorage(() async {
    final count = await _db.delete(
      table,
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
    return count > 0;
  });
}
