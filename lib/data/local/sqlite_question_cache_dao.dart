import '../../core/errors/app_exception.dart';
import '../../domain/models/category.dart';
import '../../domain/models/question.dart';
import '../../domain/repositories/question_cache_dao.dart';
import 'app_database.dart';

class SqliteQuestionCacheDao implements QuestionCacheDao {
  SqliteQuestionCacheDao(this._database);

  final AppDatabase _database;

  @override
  Future<void> upsertCategories(List<Category> categories) => _guard(() async {
    final db = await _database.database;
    await db.transaction((transaction) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final category in categories) {
        await transaction.rawInsert(
          '''
INSERT INTO categories (id, name, question_count, updated_at)
VALUES (?, ?, ?, ?)
ON CONFLICT(id) DO UPDATE SET
  name = excluded.name,
  question_count = excluded.question_count,
  updated_at = excluded.updated_at
''',
          <Object?>[category.id, category.name, category.questionCount, now],
        );
      }
    });
  });

  @override
  Future<void> upsertQuestions(List<Question> questions) => _guard(() async {
    final db = await _database.database;
    await db.transaction((transaction) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final question in questions) {
        await transaction.rawInsert(
          '''
INSERT INTO cached_questions (
  id, category_id, difficulty, question_text, option_0, option_1,
  option_2, option_3, correct_index, used, last_used_at, fetched_at
)
VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, NULL, ?)
ON CONFLICT(id) DO UPDATE SET
  category_id = excluded.category_id,
  difficulty = excluded.difficulty,
  question_text = excluded.question_text,
  option_0 = excluded.option_0,
  option_1 = excluded.option_1,
  option_2 = excluded.option_2,
  option_3 = excluded.option_3,
  correct_index = excluded.correct_index,
  fetched_at = excluded.fetched_at
''',
          <Object?>[
            question.id,
            question.categoryId,
            question.difficulty,
            question.text,
            ...question.options,
            question.correctIndex,
            now,
          ],
        );
      }
    });
  });

  @override
  Future<List<Question>> takeUnused({
    required int count,
    int? categoryId,
    String? difficulty,
  }) => _guard(() async {
    if (count < 1) return const <Question>[];

    final db = await _database.database;
    return db.transaction((transaction) async {
      final filter = _questionFilter(categoryId, difficulty);
      final rows = await transaction.query(
        'cached_questions',
        where: filter.where,
        whereArgs: filter.arguments,
        orderBy: 'fetched_at, rowid',
      );
      final selected = rows
          .where((row) => row['used'] == 0)
          .take(count)
          .toList();

      if (selected.length < count) {
        selected.addAll(
          rows
              .where(
                (row) => !selected.any((taken) => taken['id'] == row['id']),
              )
              .take(count - selected.length),
        );
      }

      if (selected.isNotEmpty) {
        final ids = selected.map((row) => row['id']).toList();
        final placeholders = List<String>.filled(ids.length, '?').join(', ');
        await transaction.rawUpdate(
          '''
UPDATE cached_questions
SET used = 1, last_used_at = ?
WHERE id IN ($placeholders)
''',
          <Object?>[DateTime.now().millisecondsSinceEpoch, ...ids],
        );
      }

      return selected.map(_questionFromRow).toList(growable: false);
    });
  });

  @override
  Future<void> resetUsed() => _guard(() async {
    final db = await _database.database;
    await db.update('cached_questions', <String, Object?>{
      'used': 0,
      'last_used_at': null,
    });
  });

  @override
  Future<int> countAvailable({int? categoryId, String? difficulty}) =>
      _guard(() async {
        final db = await _database.database;
        final filter = _questionFilter(categoryId, difficulty);
        final rows = await db.rawQuery(
          'SELECT COUNT(*) AS count FROM cached_questions'
          '${filter.where.isEmpty ? '' : ' WHERE ${filter.where}'}',
          filter.arguments,
        );
        return rows.single['count']! as int;
      });

  @override
  Future<List<Category>> getCategories() => _guard(() async {
    final db = await _database.database;
    final rows = await db.query('categories', orderBy: 'name COLLATE NOCASE');
    return rows.map(_categoryFromRow).toList(growable: false);
  });

  static _QuestionFilter _questionFilter(int? categoryId, String? difficulty) {
    final conditions = <String>[];
    final arguments = <Object?>[];
    if (categoryId != null) {
      conditions.add('category_id = ?');
      arguments.add(categoryId);
    }
    if (difficulty != null) {
      conditions.add('difficulty = ?');
      arguments.add(difficulty);
    }
    return _QuestionFilter(conditions.join(' AND '), arguments);
  }

  static Category _categoryFromRow(Map<String, Object?> row) => Category(
    id: row['id']! as int,
    name: row['name']! as String,
    questionCount: row['question_count'] as int?,
  );

  static Question _questionFromRow(Map<String, Object?> row) => Question(
    id: row['id']! as String,
    categoryId: row['category_id']! as int,
    difficulty: row['difficulty']! as String,
    text: row['question_text']! as String,
    options: <String>[
      row['option_0']! as String,
      row['option_1']! as String,
      row['option_2']! as String,
      row['option_3']! as String,
    ],
    correctIndex: row['correct_index']! as int,
    source: QuestionSource.api,
  );

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on Object catch (error) {
      throw AppException.fromStorageError(error);
    }
  }
}

class _QuestionFilter {
  const _QuestionFilter(this.where, this.arguments);

  final String where;
  final List<Object?> arguments;
}
