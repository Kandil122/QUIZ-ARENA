import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/question.dart';

void main() {
  group('Category', () {
    test('two categories with the same fields are equal', () {
      const a = Category(id: 9, name: 'General Knowledge');
      const b = Category(id: 9, name: 'General Knowledge');

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('different id means not equal', () {
      const a = Category(id: 9, name: 'General Knowledge');
      const b = Category(id: 22, name: 'General Knowledge');

      expect(a, isNot(b));
    });
  });

  group('Question', () {
    const question = Question(
      id: 'q-1',
      categoryId: 9,
      difficulty: 'easy',
      text: 'Pick B',
      options: ['A', 'B', 'C', 'D'],
      correctIndex: 1,
      source: QuestionSource.api,
    );

    test('correctAnswer is the option at correctIndex', () {
      expect(question.correctAnswer, 'B');
    });

    test('two questions with the same fields are equal', () {
      const other = Question(
        id: 'q-1',
        categoryId: 9,
        difficulty: 'easy',
        text: 'Pick B',
        options: ['A', 'B', 'C', 'D'],
        correctIndex: 1,
        source: QuestionSource.api,
      );

      expect(question, other);
      expect(question.hashCode, other.hashCode);
    });

    test('a different option means not equal', () {
      const other = Question(
        id: 'q-1',
        categoryId: 9,
        difficulty: 'easy',
        text: 'Pick B',
        options: ['A', 'B', 'C', 'X'],
        correctIndex: 1,
        source: QuestionSource.api,
      );

      expect(question, isNot(other));
    });
  });
}
