import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/request_spacing_interceptor.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/token_interceptor.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/trivia_token_store.dart';
import 'package:quiz_arena/data/remote/trivia/trivia_api.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Map<String, dynamic>> _fixture(String name) async =>
    jsonDecode(await File('test/fixtures/trivia/$name').readAsString())
        as Map<String, dynamic>;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('Category decodes URL-encoded names', () {
    final category = Category.fromJson(<String, dynamic>{
      'id': 18,
      'name': 'Science%3A%20Computers',
    });

    expect(category, const Category(id: 18, name: 'Science: Computers'));
  });

  test(
    'Question decodes url3986 fields and preserves correct answer',
    () async {
      final fixture = await _fixture('api_questions_url3986.json');
      final json = (fixture['results'] as List).first as Map<String, dynamic>;

      final question = Question.fromJson(
        json,
        categoryId: 9,
        random: Random(4),
      );
      final secondDecode = Question.fromJson(
        json,
        categoryId: 9,
        random: Random(21),
      );

      expect(question.text, contains("Halley's Comet"));
      expect(question.text, isNot(contains('%')));
      expect(question.options, hasLength(4));
      expect(question.correctAnswer, '1986');
      expect(question.correctIndex, inInclusiveRange(0, 3));
      expect(question.id, secondDecode.id);
      expect(secondDecode.correctAnswer, question.correctAnswer);
    },
  );

  test('Question decodes quotes, accents and encoded percent signs', () {
    final question = Question.fromJson(
      <String, dynamic>{
        'question': 'Who%20said%20%22Caf%C3%A9%20100%25%3F%22%3F',
        'difficulty': 'easy',
        'correct_answer': 'O%27Neil%20%26%20Co.',
        'incorrect_answers': <String>['A', 'B', 'C'],
      },
      categoryId: 9,
      random: Random(1),
    );

    expect(question.text, 'Who said "Café 100%?"?');
    expect(question.correctAnswer, "O'Neil & Co.");
  });

  test(
    'TriviaApi uses its Dio for categories, questions and token calls',
    () async {
      final categories = await _fixture('api_categories.json');
      final questions = await _fixture('api_questions_url3986.json');
      final store = TriviaTokenStore(
        preferences: await SharedPreferences.getInstance(),
      );
      await store.saveToken('session-token');

      final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com/api.php'));
      final adapter = _FixtureAdapter((options) {
        switch (options.uri.path) {
          case '/api_category.php':
            return categories;
          case '/api.php':
            return questions;
          case '/api_token.php':
            if (options.queryParameters['command'] == 'request') {
              return <String, dynamic>{
                'response_code': 0,
                'token': 'requested-token',
              };
            }
            return <String, dynamic>{'response_code': 0};
          default:
            throw StateError('Unexpected endpoint: ${options.uri.path}');
        }
      });
      dio.httpClientAdapter = adapter;
      dio.interceptors.addAll(<Interceptor>[
        TokenInterceptor(store: store, dio: dio),
        RequestSpacingInterceptor(minimumInterval: Duration.zero),
      ]);
      final api = TriviaApi(dio);

      final categoryList = await api.fetchCategories();
      final fetchedQuestions = await api.fetchQuestions(amount: 2);
      final token = await api.requestToken();
      await api.resetToken(token);

      expect(
        categoryList,
        contains(const Category(id: 9, name: 'General Knowledge')),
      );
      expect(
        categoryList.every((category) => !category.name.contains('%')),
        isTrue,
      );
      expect(fetchedQuestions, hasLength(2));
      expect(
        fetchedQuestions.every((question) => question.categoryId == 9),
        isTrue,
      );
      expect(
        fetchedQuestions.every((question) => question.options.length == 4),
        isTrue,
      );
      expect(
        fetchedQuestions.every(
          (question) =>
              !question.text.contains('%') &&
              question.options.every((option) => !option.contains('%')),
        ),
        isTrue,
      );
      expect(token, 'requested-token');
      expect(adapter.requests.map((options) => options.uri.path), <String>[
        '/api_category.php',
        '/api.php',
        '/api_token.php',
        '/api_token.php',
      ]);

      final questionRequest = adapter.requests[1];
      expect(questionRequest.queryParameters['amount'], 2);
      expect(questionRequest.queryParameters['type'], 'multiple');
      expect(questionRequest.queryParameters['encode'], 'url3986');
      expect(questionRequest.queryParameters['token'], 'session-token');
      expect(adapter.requests[2].queryParameters['token'], isNull);
      expect(adapter.requests[3].queryParameters['command'], 'reset');
      expect(adapter.requests[3].queryParameters['token'], 'requested-token');
    },
  );

  test('fetchQuestions sends the requested category and difficulty', () async {
    final questions = await _fixture('api_questions_url3986.json');
    final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com/api.php'));
    final adapter = _FixtureAdapter((_) => questions);
    dio.httpClientAdapter = adapter;
    final api = TriviaApi(dio);

    await api.fetchQuestions(amount: 2, categoryId: 9, difficulty: 'easy');

    expect(adapter.requests.single.queryParameters['category'], 9);
    expect(adapter.requests.single.queryParameters['difficulty'], 'easy');
  });
}

class _FixtureAdapter implements HttpClientAdapter {
  _FixtureAdapter(this._body);

  final Map<String, dynamic> Function(RequestOptions options) _body;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(_body(options)),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
