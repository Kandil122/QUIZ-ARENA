import '../models/category.dart';
import '../models/question.dart';

/// Offline cache of API categories and questions. Owner: Member C.
/// Used by: Member A's `TriviaRepository` implementation (A-11).
///
/// Backed by the `categories` and `cached_questions` tables
/// (docs/database/schema.md). Errors are thrown as `Storage` exceptions.
abstract class QuestionCacheDao {
  /// Inserts or updates [questions]. Updating a question that is already
  /// cached never clears its "used" flag. The questions' categories must be
  /// saved first with [upsertCategories].
  Future<void> upsertQuestions(List<Question> questions);

  /// Returns up to [count] cached questions that were not served yet, and
  /// marks them as used. Filters by [categoryId] and [difficulty] when they
  /// are given.
  ///
  /// No-repeat rule (C-09): when fewer than [count] unused questions are
  /// left, the used flags of the matching questions only (that category, and
  /// that difficulty when given) are reset and the rest are taken from them,
  /// least recently served first. A question only repeats once all of them
  /// were used, and other categories keep their progress.
  /// Returns fewer than [count] only when the cache holds fewer matching
  /// questions, and an empty list when it holds none.
  Future<List<Question>> takeUnused({
    required int count,
    int? categoryId,
    String? difficulty,
  });

  /// Clears the no-repeat flags for a new trivia session.
  Future<void> resetUsed();

  /// How many questions are cached for [categoryId] (all categories when
  /// null), used or not. Offline games can use at most this many.
  Future<int> countAvailable({int? categoryId, String? difficulty});

  /// Clears the used flags of [categoryId] (every category when null), so
  /// its questions can be served again. Other categories are not touched.
  /// Backs `TriviaRepository.resetSession`.
  Future<void> resetUsed({int? categoryId});

  /// Inserts or updates [categories].
  Future<void> upsertCategories(List<Category> categories);

  /// All cached categories, sorted by name.
  Future<List<Category>> getCategories();
}
