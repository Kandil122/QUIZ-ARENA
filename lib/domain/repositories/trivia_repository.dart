import '../models/category.dart';
import '../models/question.dart';

/// Source of categories and questions. Owner of the real version: Member A.
///
/// Screens and view-models only use this interface, so they work the same
/// with the fake (useFakes = true) and with the real API + cache.
abstract class TriviaRepository {
  /// All categories. The real version asks the API first and falls back to
  /// the cache; [forceRefresh] skips the cache.
  Future<List<Category>> getCategories({bool forceRefresh = false});

  /// Up to [amount] questions, filtered by [categoryId] and [difficulty]
  /// when they are given. Throws a `NoResults` exception when nothing
  /// matches.
  Future<List<Question>> getQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  });

  /// Forget which questions were already served, so they can repeat.
  Future<void> resetSession();
}
