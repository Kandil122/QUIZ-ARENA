import 'dart:math';

import '../../core/errors/app_exception.dart';
import '../../domain/models/category.dart';
import '../../domain/models/question.dart';
import '../../domain/repositories/trivia_repository.dart';
import 'fake_trivia_data.dart';

/// In-memory [TriviaRepository] with hard-coded sample questions.
///
/// Used when useFakes = true and in tests, so every screen can show
/// realistic questions with no network. Questions that were already served
/// are used last, until [resetSession] is called.
class FakeTriviaRepository implements TriviaRepository {
  FakeTriviaRepository({
    List<Category> categories = fakeCategories,
    List<Question> questions = fakeQuestions,
    Random? random,
  }) : _categories = List<Category>.unmodifiable(categories),
       _questions = List<Question>.unmodifiable(questions),
       _random = random ?? Random();

  final List<Category> _categories;
  final List<Question> _questions;
  final Random _random;
  final Set<String> _servedIds = <String>{};

  @override
  Future<List<Category>> getCategories({bool forceRefresh = false}) async {
    return _categories;
  }

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async {
    if (amount < 1) throw const InvalidParameter();

    final matching = <Question>[
      for (final question in _questions)
        if ((categoryId == null || question.categoryId == categoryId) &&
            (difficulty == null || question.difficulty == difficulty))
          question,
    ];
    if (matching.isEmpty) throw const NoResults();

    final fresh = matching.where((q) => !_servedIds.contains(q.id)).toList();
    final used = matching.where((q) => _servedIds.contains(q.id)).toList();
    fresh.shuffle(_random);
    used.shuffle(_random);

    final picked = <Question>[...fresh, ...used].take(amount).toList();
    _servedIds.addAll(picked.map((q) => q.id));
    return picked;
  }

  @override
  Future<void> resetSession() async {
    _servedIds.clear();
  }
}
