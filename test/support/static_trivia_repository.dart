import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';

/// Three questions in a fixed order: easy, medium, hard.
const List<Question> testQuestions = <Question>[
  Question(
    id: 't1',
    categoryId: 9,
    difficulty: 'easy',
    text: 'Which planet is the Red Planet?',
    options: ['Venus', 'Mars', 'Jupiter', 'Mercury'],
    correctIndex: 1,
    source: QuestionSource.api,
  ),
  Question(
    id: 't2',
    categoryId: 9,
    difficulty: 'medium',
    text: 'How many continents are there?',
    options: ['5', '6', '7', '8'],
    correctIndex: 2,
    source: QuestionSource.api,
  ),
  Question(
    id: 't3',
    categoryId: 9,
    difficulty: 'hard',
    text: 'Which gas do plants take in?',
    options: ['Oxygen', 'Carbon dioxide', 'Nitrogen', 'Helium'],
    correctIndex: 1,
    source: QuestionSource.api,
  ),
];

/// Returns the given questions in order, so tests know what comes next.
class StaticTriviaRepository implements TriviaRepository {
  StaticTriviaRepository([this.questions = testQuestions]);

  final List<Question> questions;

  @override
  Future<List<Category>> getCategories({bool forceRefresh = false}) async =>
      const <Category>[];

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async => questions.take(amount).toList();

  @override
  Future<void> resetSession() async {}
}
