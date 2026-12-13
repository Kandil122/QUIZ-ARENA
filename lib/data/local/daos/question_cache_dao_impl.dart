import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../domain/models/category.dart';
import '../../../domain/models/question.dart';
import '../../../domain/repositories/question_cache_dao.dart';
import '../app_database.dart';
import 'category_dao.dart';
import 'storage_guard.dart';

/// [QuestionCacheDao] on SQLite (`categories` + `cached_questions`).
/// Owner: Member C (C-06, #39). Used by Member A's TriviaRepository (A-11).
///
/// * Upserts only touch the content columns, so re-fetching a question keeps
///   its `used` flag and `last_used_at`.
/// * No-repeat rule (C-09): [takeUnused] serves unused questions and marks
///   them used. Only when fewer are left than asked for does it reset the
///   flags, and only of the matching questions (that category, and that
///   difficulty when given), so other categories keep their progress.
/// * Questions are served least recently served first (`last_used_at`,
///   never-served first), then in insertion order (`rowid`). A new round
///   therefore follows the same order as the one before.
/// * [takeUnused] runs in one transaction, so two games started at the same
///   time can never be handed the same question.
/// * SQLite errors are thrown as `Storage` exceptions.
/// * Every call goes through [AppDatabase.run], so it keeps working after
///   the database was closed in the background and opened again (C-10).
class QuestionCacheDaoImpl implements QuestionCacheDao {
  QuestionCacheDaoImpl(this._appDatabase, {DateTime Function()? clock})
    : _clockOverride = clock,
      _clock = clock ?? DateTime.now;

  final AppDatabase _appDatabase;
  final DateTime Function()? _clockOverride;
  final DateTime Function() _clock;

  Future<T> _guarded<T>(Future<T> Function(Database db) body) =>
      guardStorage(() => _appDatabase.run(body));

  static const String table = 'cached_questions';

  static const String _upsertSql = '''
INSERT INTO cached_questions (
  id, category_id, difficulty, question_text,
  option_0, option_1, option_2, option_3, correct_index, fetched_at
) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
ON CONFLICT(id) DO UPDATE SET
  category_id = excluded.category_id,
  difficulty = excluded.difficulty,
  question_text = excluded.question_text,
  option_0 = excluded.option_0,
  option_1 = excluded.option_1,
  option_2 = excluded.option_2,
  option_3 = excluded.option_3,
  correct_index = excluded.correct_index,
  fetched_at = excluded.fetched_at''';

  @override
  Future<void> upsertQuestions(List<Question> questions) =>
      _guarded((db) async {
        if (questions.isEmpty) return;
        final now = _clock().millisecondsSinceEpoch;
        final batch = db.batch();
        for (final question in questions) {
          if (question.options.length != 4) {
            throw ArgumentError.value(
              question,
              'questions',
              'A cached question needs exactly 4 options.',
            );
          }
          batch.rawInsert(_upsertSql, <Object?>[
            question.id,
            question.categoryId,
            question.difficulty,
            question.text,
            ...question.options,
            question.correctIndex,
            now,
          ]);
        }
        await batch.commit(noResult: true);
      });

  @override
  Future<List<Question>> takeUnused({
    required int count,
    int? categoryId,
    String? difficulty,
  }) => _guarded((db) async {
    if (count <= 0) return const <Question>[];
    final filter = _Filter(categoryId: categoryId, difficulty: difficulty);

    return db.transaction((txn) async {
      final taken = await _select(txn, filter, unusedOnly: true, limit: count);

      if (taken.length < count) {
        // Every matching question was served: start a new round, but do not
        // hand out the ones just taken twice in the same game.
        await txn.update(
          table,
          <String, Object?>{'used': 0},
          where: filter.where,
          whereArgs: filter.args,
        );
        taken.addAll(
          await _select(
            txn,
            filter,
            unusedOnly: true,
            limit: count - taken.length,
            excludeIds: taken.map((row) => row.id).toList(),
          ),
        );
      }

      if (taken.isNotEmpty) {
        final ids = taken.map((row) => row.id).toList();
        await txn.update(
          table,
          <String, Object?>{
            'used': 1,
            'last_used_at': _clock().millisecondsSinceEpoch,
          },
          where: 'id IN (${_placeholders(ids.length)})',
          whereArgs: ids,
        );
      }
      return taken;
    });
  });

  @override
  Future<int> countAvailable({int? categoryId, String? difficulty}) =>
      _guarded((db) async {
        final filter = _Filter(categoryId: categoryId, difficulty: difficulty);
        final rows = await db.rawQuery(
          'SELECT COUNT(*) AS n FROM $table'
          '${filter.where == null ? '' : ' WHERE ${filter.where}'}',
          filter.args,
        );
        return rows.first['n']! as int;
      });

  /// How many matching questions have not been served in the current round.
  /// Not part of [QuestionCacheDao]; useful for C-09 and debugging.
  Future<int> countUnused({int? categoryId, String? difficulty}) =>
      _guarded((db) async {
        final filter = _Filter(categoryId: categoryId, difficulty: difficulty);
        final rows = await db.rawQuery(
          'SELECT COUNT(*) AS n FROM $table WHERE '
          '${filter.and('used = 0')}',
          filter.args,
        );
        return rows.first['n']! as int;
      });

  @override
  Future<void> resetUsed({int? categoryId}) => _guarded((db) async {
    final filter = _Filter(categoryId: categoryId);
    await db.update(
      table,
      <String, Object?>{'used': 0},
      where: filter.where,
      whereArgs: filter.args,
    );
  });

  @override
  Future<void> upsertCategories(List<Category> categories) => _guarded(
    (db) => CategoryDao(db, clock: _clockOverride).upsertAll(categories),
  );

  @override
  Future<List<Category>> getCategories() =>
      _guarded((db) => CategoryDao(db).getAll());

  Future<List<Question>> _select(
    DatabaseExecutor db,
    _Filter filter, {
    required bool unusedOnly,
    required int limit,
    List<String> excludeIds = const <String>[],
  }) async {
    final conditions = <String>[
      if (unusedOnly) 'used = 0',
      if (excludeIds.isNotEmpty)
        'id NOT IN (${_placeholders(excludeIds.length)})',
    ];
    final rows = await db.query(
      table,
      where: filter.and(conditions.isEmpty ? null : conditions.join(' AND ')),
      whereArgs: <Object?>[...filter.args, ...excludeIds],
      orderBy: 'last_used_at, rowid',
      limit: limit,
    );
    return rows.map(_fromRow).toList();
  }

  static String _placeholders(int n) => List<String>.filled(n, '?').join(', ');

  static Question _fromRow(Map<String, Object?> row) => Question(
    id: row['id']! as String,
    categoryId: row['category_id']! as int,
    difficulty: row['difficulty']! as String,
    text: row['question_text']! as String,
    options: List<String>.unmodifiable(<String>[
      row['option_0']! as String,
      row['option_1']! as String,
      row['option_2']! as String,
      row['option_3']! as String,
    ]),
    correctIndex: row['correct_index']! as int,
    source: QuestionSource.api,
  );
}

/// Optional category/difficulty filter shared by the queries above.
class _Filter {
  _Filter({this.categoryId, this.difficulty});

  final int? categoryId;
  final String? difficulty;

  List<String> get _parts => <String>[
    if (categoryId != null) 'category_id = ?',
    if (difficulty != null) 'difficulty = ?',
  ];

  /// The WHERE clause, or null when nothing is filtered.
  String? get where => _parts.isEmpty ? null : _parts.join(' AND ');

  List<Object?> get args => <Object?>[?categoryId, ?difficulty];

  /// [where] joined with [extra]; null only when both are empty.
  String? and(String? extra) {
    final parts = <String>[..._parts, ?extra];
    return parts.isEmpty ? null : parts.join(' AND ');
  }
}
