import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_question_cache_dao.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/question.dart';

Question _question(String id, int categoryId, {String difficulty = 'easy'}) =>
    Question(
      id: id,
      categoryId: categoryId,
      difficulty: difficulty,
      text: 'Question $id',
      options: const ['A', 'B', 'C', 'D'],
      correctIndex: 0,
      source: QuestionSource.api,
    );

void main() {
  late FakeQuestionCacheDao dao;

  setUp(() {
    dao = FakeQuestionCacheDao(
      categories: const [
        Category(id: 22, name: 'Geography'),
        Category(id: 9, name: 'General Knowledge'),
      ],
      questions: [
        _question('a', 9),
        _question('b', 9),
        _question('c', 9, difficulty: 'hard'),
        _question('d', 22),
      ],
    );
  });

  test('categories are sorted by name and can be upserted', () async {
    expect((await dao.getCategories()).map((c) => c.id), [9, 22]);

    await dao.upsertCategories(const [
      Category(id: 9, name: 'Zoology'),
      Category(id: 18, name: 'Computers'),
    ]);

    expect((await dao.getCategories()).map((c) => c.name), [
      'Computers',
      'Geography',
      'Zoology',
    ]);
  });

  test('countAvailable filters by category and difficulty', () async {
    expect(await dao.countAvailable(), 4);
    expect(await dao.countAvailable(categoryId: 9), 3);
    expect(await dao.countAvailable(categoryId: 9, difficulty: 'hard'), 1);
    expect(await dao.countAvailable(categoryId: 99), 0);
  });

  test('takeUnused never repeats until the category is exhausted', () async {
    final first = await dao.takeUnused(count: 2, categoryId: 9);
    final second = await dao.takeUnused(count: 1, categoryId: 9);

    final served = {...first, ...second}.map((q) => q.id);
    expect(served, unorderedEquals(['a', 'b', 'c']));
    expect(dao.isUsed('d'), isFalse, reason: 'other categories untouched');

    // All 3 were used: the next game starts a new round.
    final third = await dao.takeUnused(count: 2, categoryId: 9);
    expect(third, hasLength(2));
  });

  test('a partial round is topped up without duplicates', () async {
    await dao.takeUnused(count: 2, categoryId: 9);

    final next = await dao.takeUnused(count: 3, categoryId: 9);

    expect(next.map((q) => q.id).toSet(), hasLength(3));
    expect(next.first.id, 'c', reason: 'the unused one comes first');
  });

  test('takeUnused returns what exists when the cache is small', () async {
    expect(await dao.takeUnused(count: 5, categoryId: 22), hasLength(1));
    expect(await dao.takeUnused(count: 5, categoryId: 99), isEmpty);
    expect(await dao.takeUnused(count: 0), isEmpty);
  });

  test('upserting a cached question keeps its used flag', () async {
    await dao.takeUnused(count: 1, categoryId: 22);
    expect(dao.isUsed('d'), isTrue);

    await dao.upsertQuestions([_question('d', 22, difficulty: 'medium')]);

    expect(dao.isUsed('d'), isTrue);
    expect(await dao.countAvailable(categoryId: 22, difficulty: 'medium'), 1);
  });

  test('sample cache data is valid', () {
    final categoryIds = fakeCachedCategories.map((c) => c.id).toSet();
    for (final question in fakeCachedQuestions) {
      expect(question.options.toSet(), hasLength(4));
      expect(categoryIds, contains(question.categoryId));
    }
  });
}
