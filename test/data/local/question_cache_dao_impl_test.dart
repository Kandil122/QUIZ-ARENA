import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/question_cache_dao_impl.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/repositories/question_cache_dao.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Question question(
  String id, {
  int categoryId = 9,
  String difficulty = 'easy',
  String? text,
}) => Question(
  id: id,
  categoryId: categoryId,
  difficulty: difficulty,
  text: text ?? 'Question $id?',
  options: const <String>['A', 'B', 'C', 'D'],
  correctIndex: 1,
  source: QuestionSource.api,
);

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late Database db;
  late QuestionCacheDaoImpl dao;

  const categories = <Category>[
    Category(id: 9, name: 'General Knowledge'),
    Category(id: 22, name: 'Geography'),
  ];

  setUp(() async {
    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    db = await appDatabase.database;
    dao = QuestionCacheDaoImpl(
      appDatabase,
      clock: () => DateTime.utc(2026, 12, 13),
    );
    await dao.upsertCategories(categories);
  });

  tearDown(() => appDatabase.close());

  Future<Map<String, Object?>> rowOf(String id) async => (await db.query(
    'cached_questions',
    where: 'id = ?',
    whereArgs: <Object>[id],
  )).single;

  test('implements the QuestionCacheDao contract A-11 uses', () {
    expect(dao, isA<QuestionCacheDao>());
  });

  group('categories', () {
    test(
      'getCategories returns the upserted categories sorted by name',
      () async {
        await dao.upsertCategories(const <Category>[
          Category(id: 18, name: 'Science: Computers'),
        ]);

        expect((await dao.getCategories()).map((c) => c.name), <String>[
          'General Knowledge',
          'Geography',
          'Science: Computers',
        ]);
      },
    );
  });

  group('upsertQuestions', () {
    test('stores questions that come back unchanged', () async {
      final q = question('q1');
      await dao.upsertQuestions(<Question>[q]);

      expect(await dao.takeUnused(count: 1), <Question>[q]);
    });

    test('upserting the same question twice does not duplicate it', () async {
      await dao.upsertQuestions(<Question>[question('q1')]);
      await dao.upsertQuestions(<Question>[question('q1', text: 'Edited?')]);

      expect(await dao.countAvailable(), 1);
      expect((await rowOf('q1'))['question_text'], 'Edited?');
    });

    test('re-fetching a used question keeps its used flag', () async {
      await dao.upsertQuestions(<Question>[question('q1'), question('q2')]);
      await dao.takeUnused(count: 1);
      expect((await rowOf('q1'))['used'], 1);

      await dao.upsertQuestions(<Question>[question('q1'), question('q2')]);

      expect((await rowOf('q1'))['used'], 1);
      expect(await dao.countUnused(), 1);
    });

    test('a question whose category is not cached throws Storage', () async {
      expect(
        () => dao.upsertQuestions(<Question>[question('q1', categoryId: 77)]),
        throwsA(isA<Storage>()),
      );
    });
  });

  group('takeUnused', () {
    setUp(() async {
      await dao.upsertQuestions(<Question>[
        question('g1'),
        question('g2'),
        question('g3', difficulty: 'hard'),
        question('geo1', categoryId: 22),
        question('geo2', categoryId: 22),
      ]);
    });

    test('returns questions in cache order and marks them used', () async {
      final taken = await dao.takeUnused(count: 2, categoryId: 9);

      expect(taken.map((q) => q.id), <String>['g1', 'g2']);
      expect((await rowOf('g1'))['used'], 1);
      expect(
        (await rowOf('g1'))['last_used_at'],
        DateTime.utc(2026, 12, 13).millisecondsSinceEpoch,
      );
      expect((await rowOf('g3'))['used'], 0);
    });

    test('filters by category and difficulty', () async {
      expect(
        (await dao.takeUnused(
          count: 5,
          categoryId: 9,
          difficulty: 'hard',
        )).map((q) => q.id),
        <String>['g3'],
      );
      expect(
        (await dao.takeUnused(count: 5, categoryId: 22)).map((q) => q.id),
        <String>['geo1', 'geo2'],
      );
    });

    test('does not repeat until every matching question was served', () async {
      final first = await dao.takeUnused(count: 2, categoryId: 9);
      final second = await dao.takeUnused(count: 1, categoryId: 9);

      expect(
        <String>{...first.map((q) => q.id), ...second.map((q) => q.id)},
        <String>{'g1', 'g2', 'g3'},
      );
    });

    test('when exhausted, resets only the matching questions', () async {
      await dao.takeUnused(count: 2, categoryId: 9);
      await dao.takeUnused(count: 1, categoryId: 22);

      // 1 unused left in category 9: take it, then refill from the reset.
      final taken = await dao.takeUnused(count: 2, categoryId: 9);

      expect(taken.map((q) => q.id), <String>['g3', 'g1']);
      expect(taken.toSet(), hasLength(2));
      // Category 22 keeps its progress.
      expect((await rowOf('geo1'))['used'], 1);
      expect((await rowOf('geo2'))['used'], 0);
    });

    test('returns fewer only when the cache holds fewer', () async {
      final taken = await dao.takeUnused(count: 10, categoryId: 22);

      expect(taken.map((q) => q.id), <String>['geo1', 'geo2']);
    });

    test('returns an empty list when nothing matches or count <= 0', () async {
      expect(await dao.takeUnused(count: 3, categoryId: 99), isEmpty);
      expect(await dao.takeUnused(count: 0), isEmpty);
    });
  });

  group('countAvailable', () {
    test('counts used and unused questions with the filters', () async {
      await dao.upsertQuestions(<Question>[
        question('g1'),
        question('g2', difficulty: 'hard'),
        question('geo1', categoryId: 22),
      ]);
      await dao.takeUnused(count: 1, categoryId: 9);

      expect(await dao.countAvailable(), 3);
      expect(await dao.countAvailable(categoryId: 9), 2);
      expect(await dao.countAvailable(categoryId: 9, difficulty: 'hard'), 1);
      expect(await dao.countAvailable(difficulty: 'easy'), 2);
      expect(await dao.countAvailable(categoryId: 99), 0);
    });
  });

  test('deleting a category cascades to its cached questions', () async {
    await dao.upsertQuestions(<Question>[
      question('g1'),
      question('geo1', categoryId: 22),
    ]);

    await db.delete('categories', where: 'id = ?', whereArgs: <Object>[9]);

    expect(await dao.countAvailable(), 1);
  });
}
