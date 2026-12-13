import '../../domain/models/category.dart';
import '../../domain/models/question.dart';
import '../../domain/repositories/question_cache_dao.dart';

/// In-memory [QuestionCacheDao] with the same no-repeat rule as the real
/// SQLite version.
class FakeQuestionCacheDao implements QuestionCacheDao {
  FakeQuestionCacheDao({
    List<Category> categories = const <Category>[],
    List<Question> questions = const <Question>[],
  }) {
    for (final category in categories) {
      _categories[category.id] = category;
    }
    for (final question in questions) {
      _questions[question.id] = _CachedQuestion(question);
    }
  }

  final Map<int, Category> _categories = <int, Category>{};

  /// Keeps insertion order, like rows without an ORDER BY.
  final Map<String, _CachedQuestion> _questions = <String, _CachedQuestion>{};

  /// Whether [questionId] is currently marked used. For tests.
  bool isUsed(String questionId) => _questions[questionId]?.used ?? false;

  @override
  Future<void> upsertQuestions(List<Question> questions) async {
    for (final question in questions) {
      final existing = _questions[question.id];
      if (existing != null) {
        existing.question = question;
      } else {
        _questions[question.id] = _CachedQuestion(question);
      }
    }
  }

  @override
  Future<List<Question>> takeUnused({
    required int count,
    int? categoryId,
    String? difficulty,
  }) async {
    if (count <= 0) return const <Question>[];

    final matching = _questions.values
        .where(
          (row) =>
              (categoryId == null || row.question.categoryId == categoryId) &&
              (difficulty == null || row.question.difficulty == difficulty),
        )
        .toList();

    final taken = matching.where((row) => !row.used).take(count).toList();

    if (taken.length < count) {
      // Every matching question was served: start a new round, but don't
      // hand out the ones just taken twice in the same game.
      for (final row in matching) {
        row.used = false;
      }
      taken.addAll(
        matching
            .where((row) => !taken.contains(row))
            .take(count - taken.length),
      );
    }

    for (final row in taken) {
      row.used = true;
    }
    return taken.map((row) => row.question).toList();
  }

  @override
  Future<void> resetUsed() async {
    for (final row in _questions.values) {
      row.used = false;
    }
  }

  @override
  Future<int> countAvailable({int? categoryId, String? difficulty}) async {
    return _questions.values
        .where(
          (row) =>
              (categoryId == null || row.question.categoryId == categoryId) &&
              (difficulty == null || row.question.difficulty == difficulty),
        )
        .length;
  }

  @override
  Future<void> resetUsed({int? categoryId}) async {
    for (final row in _questions.values) {
      if (categoryId == null || row.question.categoryId == categoryId) {
        row.used = false;
      }
    }
  }

  @override
  Future<void> upsertCategories(List<Category> categories) async {
    for (final category in categories) {
      _categories[category.id] = category;
    }
  }

  @override
  Future<List<Category>> getCategories() async {
    final categories = _categories.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return categories;
  }
}

class _CachedQuestion {
  _CachedQuestion(this.question);

  Question question;
  bool used = false;
}
