import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/sqlite_question_cache_dao.dart';
import 'package:quiz_arena/data/remote/trivia/trivia_api.dart';
import 'package:quiz_arena/data/repositories/fake_question_cache_dao.dart';
import 'package:quiz_arena/data/repositories/trivia_repository_impl.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  const category = Category(id: 9, name: 'General Knowledge');
  const question = Question(
    id: 'api-question-1',
    categoryId: 9,
    difficulty: 'easy',
    text: 'Which planet is known as the Red Planet?',
    options: <String>['Venus', 'Mars', 'Jupiter', 'Mercury'],
    correctIndex: 1,
    source: QuestionSource.api,
  );

  test('fetches and caches categories and questions while online', () async {
    final api = _FakeTriviaApi(
      categories: const <Category>[category],
      questions: const <Question>[question],
    );
    final cache = FakeQuestionCacheDao();
    final repository = TriviaRepositoryImpl(api: api, cache: cache);

    final questions = await repository.getQuestions(
      amount: 1,
      categoryId: category.id,
      difficulty: 'easy',
    );

    expect(questions, const <Question>[question]);
    expect(await cache.getCategories(), const <Category>[category]);
    expect(api.categoryRequests, 1);
    expect(api.questionRequests, 1);

    api.questionError = const Network();
    final offlineQuestions = await repository.getQuestions(
      amount: 1,
      categoryId: category.id,
      difficulty: 'easy',
    );
    expect(offlineQuestions, const <Question>[question]);
    expect(api.questionRequests, 2);
  });

  test(
    'SQLite cache serves the same category after an online game goes offline',
    () async {
      final database = AppDatabase(factory: databaseFactoryFfi);
      addTearDown(database.close);
      final online = TriviaRepositoryImpl(
        api: _FakeTriviaApi(
          categories: const <Category>[category],
          questions: const <Question>[question],
        ),
        cache: SqliteQuestionCacheDao(database),
      );

      expect(
        await online.getQuestions(amount: 1, categoryId: category.id),
        const <Question>[question],
      );

      final offline = TriviaRepositoryImpl(
        api: _FakeTriviaApi(questionError: const Network()),
        cache: SqliteQuestionCacheDao(database),
      );
      expect(
        await offline.getQuestions(amount: 1, categoryId: category.id),
        const <Question>[question],
      );
    },
  );

  test(
    'uses matching unused cached questions when the API is offline',
    () async {
      final api = _FakeTriviaApi(questionError: const Network());
      final cache = FakeQuestionCacheDao(
        categories: const <Category>[category],
        questions: const <Question>[question],
      );
      final repository = TriviaRepositoryImpl(api: api, cache: cache);

      final result = await repository.getQuestions(
        amount: 3,
        categoryId: category.id,
        difficulty: 'easy',
      );

      expect(result, const <Question>[question]);
      expect(api.questionRequests, 1);
      expect(cache.isUsed(question.id), isTrue);
    },
  );

  test('resetSession makes cached questions available again', () async {
    final api = _FakeTriviaApi(questionError: const Network());
    final cache = FakeQuestionCacheDao(
      categories: const <Category>[category],
      questions: const <Question>[question],
    );
    final repository = TriviaRepositoryImpl(api: api, cache: cache);

    await repository.getQuestions(amount: 1, categoryId: category.id);
    expect(cache.isUsed(question.id), isTrue);

    await repository.resetSession();

    expect(cache.isUsed(question.id), isFalse);
  });

  test('gives a clear message when offline with no cached questions', () async {
    final api = _FakeTriviaApi(questionError: const Network());
    final repository = TriviaRepositoryImpl(
      api: api,
      cache: FakeQuestionCacheDao(categories: const <Category>[category]),
    );

    await expectLater(
      repository.getQuestions(amount: 1, categoryId: category.id),
      throwsA(
        isA<NoResults>().having(
          (error) => error.message,
          'message',
          contains('No questions are saved for offline play'),
        ),
      ),
    );
  });

  test('returns cached categories when fetching them fails', () async {
    final api = _FakeTriviaApi(categoryError: const Network());
    final repository = TriviaRepositoryImpl(
      api: api,
      cache: FakeQuestionCacheDao(categories: const <Category>[category]),
    );

    expect(await repository.getCategories(), const <Category>[category]);
  });

  test('force refresh reports an API error instead of serving cached data', () {
    final repository = TriviaRepositoryImpl(
      api: _FakeTriviaApi(categoryError: const Network()),
      cache: FakeQuestionCacheDao(categories: const <Category>[category]),
    );

    expect(
      repository.getCategories(forceRefresh: true),
      throwsA(isA<Network>()),
    );
  });

  test('rejects invalid question counts before making API calls', () async {
    final api = _FakeTriviaApi();
    final repository = TriviaRepositoryImpl(
      api: api,
      cache: FakeQuestionCacheDao(),
    );

    await expectLater(
      repository.getQuestions(amount: 0),
      throwsA(isA<InvalidParameter>()),
    );
    expect(api.categoryRequests, 0);
    expect(api.questionRequests, 0);
  });
}

class _FakeTriviaApi extends TriviaApi {
  _FakeTriviaApi({
    this.categories = const <Category>[],
    this.questions = const <Question>[],
    this.categoryError,
    this.questionError,
  }) : super(Dio());

  final List<Category> categories;
  final List<Question> questions;
  final Object? categoryError;
  Object? questionError;
  int categoryRequests = 0;
  int questionRequests = 0;

  @override
  Future<List<Category>> fetchCategories() async {
    categoryRequests++;
    if (categoryError case final error?) throw error;
    return categories;
  }

  @override
  Future<List<Question>> fetchQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async {
    questionRequests++;
    if (questionError case final error?) throw error;
    return questions
        .where(
          (value) =>
              (categoryId == null || value.categoryId == categoryId) &&
              (difficulty == null || value.difficulty == difficulty),
        )
        .take(amount)
        .toList();
  }
}
