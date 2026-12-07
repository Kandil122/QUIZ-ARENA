import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_trivia_data.dart';
import 'package:quiz_arena/data/repositories/fake_trivia_repository.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';

void main() {
  late FakeTriviaRepository repository;

  setUp(() {
    repository = FakeTriviaRepository(random: Random(1));
  });

  group('sample data', () {
    test('has 3 categories and at least 20 questions', () {
      expect(fakeCategories, hasLength(3));
      expect(fakeQuestions.length, greaterThanOrEqualTo(20));
    });

    test('every question is valid', () {
      final categoryIds = fakeCategories.map((c) => c.id).toSet();
      final ids = <String>{};
      for (final question in fakeQuestions) {
        expect(question.options, hasLength(4));
        expect(question.options.toSet(), hasLength(4));
        expect(question.correctIndex, inInclusiveRange(0, 3));
        expect(categoryIds, contains(question.categoryId));
        expect(['easy', 'medium', 'hard'], contains(question.difficulty));
        expect(ids.add(question.id), isTrue, reason: 'duplicate id');
      }
    });

    test('matches the JSON fixture file', () {
      final file = File('test/fixtures/trivia/fake_questions.json');
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final jsonQuestions = json['questions'] as List<dynamic>;

      expect(jsonQuestions, hasLength(fakeQuestions.length));
      for (var i = 0; i < fakeQuestions.length; i++) {
        final expected = jsonQuestions[i] as Map<String, dynamic>;
        final actual = fakeQuestions[i];
        expect(actual.id, expected['id']);
        expect(actual.categoryId, expected['categoryId']);
        expect(actual.difficulty, expected['difficulty']);
        expect(actual.text, expected['text']);
        expect(actual.options, expected['options']);
        expect(actual.correctIndex, expected['correctIndex']);
        expect(actual.source, QuestionSource.api);
      }
    });
  });

  group('getCategories', () {
    test('returns the 3 sample categories', () async {
      final categories = await repository.getCategories();

      expect(categories, fakeCategories);
    });
  });

  group('getQuestions', () {
    test('returns only the asked category and difficulty', () async {
      final questions = await repository.getQuestions(
        amount: 5,
        categoryId: 22,
        difficulty: 'easy',
      );

      expect(questions, isNotEmpty);
      for (final question in questions) {
        expect(question.categoryId, 22);
        expect(question.difficulty, 'easy');
      }
    });

    test('returns at most the asked amount', () async {
      final questions = await repository.getQuestions(amount: 5);

      expect(questions, hasLength(5));
    });

    test('returns everything that matches when there are fewer', () async {
      final questions = await repository.getQuestions(
        amount: 50,
        categoryId: 9,
      );

      final expected = fakeQuestions.where((q) => q.categoryId == 9);
      expect(questions, hasLength(expected.length));
    });

    test('throws NoResults when nothing matches', () {
      expect(
        repository.getQuestions(amount: 5, categoryId: 999),
        throwsA(isA<NoResults>()),
      );
    });

    test('throws InvalidParameter when amount is below 1', () {
      expect(
        repository.getQuestions(amount: 0),
        throwsA(isA<InvalidParameter>()),
      );
    });

    test('does not repeat questions until the pool is used up', () async {
      final first = await repository.getQuestions(amount: 10);
      final second = await repository.getQuestions(amount: 11);

      final all = [...first, ...second].map((q) => q.id).toList();
      expect(all.toSet(), hasLength(fakeQuestions.length));
    });

    test('resetSession lets served questions come back', () async {
      await repository.getQuestions(amount: fakeQuestions.length);
      await repository.resetSession();

      final again = await repository.getQuestions(amount: 3);

      expect(again, hasLength(3));
    });

    test('repeats questions when the pool is too small', () async {
      final first = await repository.getQuestions(amount: 50, categoryId: 9);
      final second = await repository.getQuestions(amount: 50, categoryId: 9);

      expect(second, hasLength(first.length));
    });
  });

  group('dependency injection', () {
    testWidgets('useFakes provides the FakeTriviaRepository', (tester) async {
      TriviaRepository? found;

      await tester.pumpWidget(
        MultiProvider(
          providers: buildAppProviders(const AppDependencyConfig.allFakes()),
          child: Builder(
            builder: (context) {
              found = context.read<TriviaRepository>();
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(found, isA<FakeTriviaRepository>());
    });
  });
}
