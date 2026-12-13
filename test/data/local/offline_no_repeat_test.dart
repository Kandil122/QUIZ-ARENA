import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/question_cache_dao_impl.dart';
import 'package:quiz_arena/data/repositories/fake_question_cache_dao.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/repositories/question_cache_dao.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// C-09 (#42): offline play never repeats a cached question until the whole
/// category has been used, and resetting one category leaves the others
/// alone. The same rules run against the SQLite DAO and the fake, so the
/// fake that screens use cannot drift from the real behaviour.

const _general = 9;
const _geography = 22;

Question question(String id, {int categoryId = _general, String? difficulty}) =>
    Question(
      id: id,
      categoryId: categoryId,
      difficulty: difficulty ?? 'easy',
      text: 'Question $id?',
      options: const <String>['A', 'B', 'C', 'D'],
      correctIndex: 0,
      source: QuestionSource.api,
    );

List<Question> category(int categoryId, int n, {String? difficulty}) =>
    <Question>[
      for (var i = 0; i < n; i++)
        question(
          'c$categoryId-${difficulty ?? 'easy'}-$i',
          categoryId: categoryId,
          difficulty: difficulty,
        ),
    ];

/// Unused questions left in [categoryId], read from the implementation.
Future<int> unusedIn(
  QuestionCacheDao dao,
  int categoryId,
  List<Question> qs,
) async {
  if (dao is QuestionCacheDaoImpl) {
    return dao.countUnused(categoryId: categoryId);
  }
  final fake = dao as FakeQuestionCacheDao;
  return qs
      .where((q) => q.categoryId == categoryId && !fake.isUsed(q.id))
      .length;
}

typedef DaoFactory = Future<QuestionCacheDao> Function();

void main() {
  sqfliteFfiInit();

  AppDatabase? appDatabase;
  var tick = 0;

  tearDown(() async {
    await appDatabase?.close();
    appDatabase = null;
  });

  Future<QuestionCacheDao> sqlite() async {
    tick = 0;
    final db = AppDatabase(factory: databaseFactoryFfi);
    appDatabase = db;
    // The clock moves one second per call, so "least recently served" is
    // well defined.
    return QuestionCacheDaoImpl(
      await db.database,
      clock: () => DateTime.utc(2026, 12, 13).add(Duration(seconds: tick++)),
    );
  }

  Future<QuestionCacheDao> fake() async => FakeQuestionCacheDao();

  for (final (name, create) in <(String, DaoFactory)>[
    ('QuestionCacheDaoImpl (SQLite)', sqlite),
    ('FakeQuestionCacheDao', fake),
  ]) {
    group(name, () {
      late QuestionCacheDao dao;

      setUp(() async {
        dao = await create();
        await dao.upsertCategories(const <Category>[
          Category(id: _general, name: 'General Knowledge'),
          Category(id: _geography, name: 'Geography'),
        ]);
      });

      Future<List<String>> take(
        int count, {
        int? categoryId,
        String? difficulty,
      }) async => (await dao.takeUnused(
        count: count,
        categoryId: categoryId,
        difficulty: difficulty,
      )).map((q) => q.id).toList();

      test(
        'N cached -> N served with no repeats -> only then repeats',
        () async {
          const n = 10;
          final cached = category(_general, n);
          await dao.upsertQuestions(cached);

          final served = <String>[];
          for (var i = 0; i < n; i++) {
            served.addAll(await take(1, categoryId: _general));
          }

          expect(served, hasLength(n));
          expect(
            served.toSet(),
            cached.map((q) => q.id).toSet(),
            reason: 'the first N served are N different questions',
          );

          final next = await take(1, categoryId: _general);
          expect(
            served,
            contains(next.single),
            reason: 'question N+1 is a repeat: the category was exhausted',
          );
        },
      );

      test(
        'games of several questions never repeat inside the round',
        () async {
          final cached = category(_general, 10);
          await dao.upsertQuestions(cached);

          // 3 games of 3 use 9 of the 10 questions.
          final round = <String>[
            for (var game = 0; game < 3; game++)
              ...await take(3, categoryId: _general),
          ];
          expect(round.toSet(), hasLength(9));

          // Game 4 gets the last unused one first, then 2 from the new round,
          // and still no question twice in the same game.
          final game4 = await take(3, categoryId: _general);
          final lastUnused = cached
              .map((q) => q.id)
              .firstWhere((id) => !round.contains(id));
          expect(game4.first, lastUnused);
          expect(game4.toSet(), hasLength(3));
          expect(round, containsAll(game4.skip(1)));
        },
      );

      test('asking for more than the cache holds returns each once', () async {
        await dao.upsertQuestions(category(_general, 4));

        final served = await take(10, categoryId: _general);

        expect(served, hasLength(4));
        expect(served.toSet(), hasLength(4));
      });

      test('exhausting one category does not reset another', () async {
        await dao.upsertQuestions(<Question>[
          ...category(_general, 3),
          ...category(_geography, 4),
        ]);
        // Serve 3 of the 4 geography questions.
        final geography = await take(3, categoryId: _geography);

        // Exhaust general knowledge twice over, forcing resets there.
        await take(3, categoryId: _general);
        await take(3, categoryId: _general);
        await take(2, categoryId: _general);

        // Geography kept its progress: the 4th question comes next, never
        // one of the 3 already served.
        final next = await take(1, categoryId: _geography);
        expect(geography, isNot(contains(next.single)));
        expect(next.single, 'c$_geography-easy-3');
      });

      test('exhausting one difficulty does not reset the others', () async {
        await dao.upsertQuestions(<Question>[
          ...category(_general, 2, difficulty: 'hard'),
          ...category(_general, 3, difficulty: 'easy'),
        ]);
        final easy = await take(2, categoryId: _general, difficulty: 'easy');

        await take(2, categoryId: _general, difficulty: 'hard');
        await take(2, categoryId: _general, difficulty: 'hard');

        final next = await take(1, categoryId: _general, difficulty: 'easy');
        expect(easy, isNot(contains(next.single)));
      });

      test('resetUsed clears only that category', () async {
        final cached = <Question>[
          ...category(_general, 3),
          ...category(_geography, 3),
        ];
        await dao.upsertQuestions(cached);
        await take(2, categoryId: _general);
        await take(2, categoryId: _geography);

        await dao.resetUsed(categoryId: _general);

        expect(await unusedIn(dao, _general, cached), 3);
        expect(await unusedIn(dao, _geography, cached), 1);
      });

      test('resetUsed without a category clears every category', () async {
        final cached = <Question>[
          ...category(_general, 3),
          ...category(_geography, 3),
        ];
        await dao.upsertQuestions(cached);
        await take(2, categoryId: _general);
        await take(2, categoryId: _geography);

        await dao.resetUsed();

        expect(await unusedIn(dao, _general, cached), 3);
        expect(await unusedIn(dao, _geography, cached), 3);
      });

      test('an automatic reset leaves other categories untouched', () async {
        final cached = <Question>[
          ...category(_general, 3),
          ...category(_geography, 3),
        ];
        await dao.upsertQuestions(cached);
        await take(2, categoryId: _geography);

        // 4 from a category of 3 forces a reset of general knowledge.
        await take(3, categoryId: _general);
        await take(1, categoryId: _general);

        expect(await unusedIn(dao, _general, cached), 2);
        expect(await unusedIn(dao, _geography, cached), 1);
      });

      test('re-fetching questions from the API keeps the progress', () async {
        final cached = category(_general, 3);
        await dao.upsertQuestions(cached);
        final served = await take(2, categoryId: _general);

        await dao.upsertQuestions(cached);

        final next = await take(1, categoryId: _general);
        expect(served, isNot(contains(next.single)));
      });
    });
  }

  group('QuestionCacheDaoImpl order', () {
    test(
      'a new round serves the least recently served questions first',
      () async {
        final dao = await sqlite();
        await dao.upsertCategories(const <Category>[
          Category(id: _general, name: 'General Knowledge'),
        ]);
        await dao.upsertQuestions(category(_general, 4));

        // Round 1 in two games: [0, 1] then [2, 3].
        await dao.takeUnused(count: 2, categoryId: _general);
        await dao.takeUnused(count: 2, categoryId: _general);

        // Round 2 starts with the questions served longest ago.
        final round2 = await dao.takeUnused(count: 4, categoryId: _general);
        expect(round2.map((q) => q.id), <String>[
          'c$_general-easy-0',
          'c$_general-easy-1',
          'c$_general-easy-2',
          'c$_general-easy-3',
        ]);
      },
    );
  });
}
