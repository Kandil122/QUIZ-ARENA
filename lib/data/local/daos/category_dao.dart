import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../domain/models/category.dart';
import 'storage_guard.dart';

/// Reads and writes the `categories` table. Owner: Member C (C-06, #39).
///
/// Upserts use `ON CONFLICT(id) DO UPDATE` so refreshing a category never
/// deletes the row (a REPLACE would cascade-delete its cached questions).
class CategoryDao {
  CategoryDao(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DatabaseExecutor _db;
  final DateTime Function() _clock;

  static const String table = 'categories';

  static const String _upsertSql = '''
INSERT INTO categories (id, name, question_count, updated_at)
VALUES (?, ?, ?, ?)
ON CONFLICT(id) DO UPDATE SET
  name = excluded.name,
  question_count = excluded.question_count,
  updated_at = excluded.updated_at''';

  /// Inserts or updates [categories] in one batch and stamps `updated_at`.
  Future<void> upsertAll(List<Category> categories) => guardStorage(() async {
    if (categories.isEmpty) return;
    final now = _clock().millisecondsSinceEpoch;
    final batch = _db.batch();
    for (final category in categories) {
      batch.rawInsert(_upsertSql, <Object?>[
        category.id,
        category.name,
        category.questionCount,
        now,
      ]);
    }
    await batch.commit(noResult: true);
  });

  /// All cached categories, sorted by name.
  Future<List<Category>> getAll() => guardStorage(() async {
    final rows = await _db.query(table, orderBy: 'name, id');
    return rows.map(_fromRow).toList();
  });

  /// The category with [id], or null when it is not cached.
  Future<Category?> findById(int id) => guardStorage(() async {
    final rows = await _db.query(
      table,
      where: 'id = ?',
      whereArgs: <Object>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : _fromRow(rows.first);
  });

  /// When the categories were last refreshed, or null when none are cached.
  /// The trivia repository can use it to decide if the cache is stale.
  Future<DateTime?> lastUpdatedAt() => guardStorage(() async {
    final rows = await _db.rawQuery(
      'SELECT MAX(updated_at) AS last FROM $table',
    );
    final last = rows.first['last'] as int?;
    return last == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(last, isUtc: true);
  });

  static Category _fromRow(Map<String, Object?> row) => Category(
    id: row['id']! as int,
    name: row['name']! as String,
    questionCount: row['question_count'] as int?,
  );
}
