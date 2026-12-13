import '../../core/errors/app_exception.dart';
import '../../domain/models/category.dart';
import '../../domain/models/question.dart';
import '../../domain/repositories/question_cache_dao.dart';
import '../../domain/repositories/trivia_repository.dart';
import '../remote/trivia/trivia_api.dart';

class TriviaRepositoryImpl implements TriviaRepository {
  TriviaRepositoryImpl({
    required TriviaApi api,
    required QuestionCacheDao cache,
  }) : _api = api, // ignore: prefer_initializing_formals
       _cache = cache; // ignore: prefer_initializing_formals

  static const String _emptyOfflineQuestionsMessage =
      'No questions are saved for offline play. Connect to the internet to '
      'load questions first.';
  static const String _emptyOfflineCategoriesMessage =
      'No categories are saved for offline play. Connect to the internet '
      'to load categories first.';

  final TriviaApi _api;
  final QuestionCacheDao _cache;
  bool _apiCategoriesLoaded = false;

  @override
  Future<List<Category>> getCategories({bool forceRefresh = false}) async {
    List<Category> categories;
    try {
      categories = await _api.fetchCategories();
    } on Object catch (error, stackTrace) {
      if (forceRefresh) Error.throwWithStackTrace(error, stackTrace);

      final cached = await _cache.getCategories();
      if (cached.isNotEmpty) return cached;
      if (_isNetworkFailure(error)) {
        throw const NoResults(_emptyOfflineCategoriesMessage);
      }
      Error.throwWithStackTrace(error, stackTrace);
    }

    await _cache.upsertCategories(categories);
    _apiCategoriesLoaded = true;
    return categories;
  }

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async {
    if (amount < 1) throw const InvalidParameter();

    try {
      await _ensureCategoriesCached(categoryId);
    } on Object catch (error, stackTrace) {
      return _cachedQuestionsOrThrow(
        error,
        stackTrace,
        amount: amount,
        categoryId: categoryId,
        difficulty: difficulty,
      );
    }

    List<Question> questions;
    try {
      questions = await _api.fetchQuestions(
        amount: amount,
        categoryId: categoryId,
        difficulty: difficulty,
      );
    } on Object catch (error, stackTrace) {
      return _cachedQuestionsOrThrow(
        error,
        stackTrace,
        amount: amount,
        categoryId: categoryId,
        difficulty: difficulty,
      );
    }

    await _cache.upsertQuestions(questions);
    return questions;
  }

  @override
  Future<void> resetSession() => _cache.resetUsed();

  Future<void> _ensureCategoriesCached(int? categoryId) async {
    final cached = await _cache.getCategories();
    final selectedCategoryCached =
        categoryId == null ||
        cached.any((category) => category.id == categoryId);
    if (selectedCategoryCached &&
        (categoryId != null || _apiCategoriesLoaded)) {
      return;
    }

    final categories = await _api.fetchCategories();
    await _cache.upsertCategories(categories);
    _apiCategoriesLoaded = true;

    if (categoryId != null &&
        categories.every((category) => category.id != categoryId)) {
      throw const NoResults('The selected trivia category is unavailable.');
    }
  }

  Future<List<Question>> _cachedQuestionsOrThrow(
    Object error,
    StackTrace stackTrace, {
    required int amount,
    required int? categoryId,
    required String? difficulty,
  }) async {
    final cached = await _cache.takeUnused(
      count: amount,
      categoryId: categoryId,
      difficulty: difficulty,
    );
    if (cached.isNotEmpty) return cached;
    if (_isNetworkFailure(error)) {
      throw const NoResults(_emptyOfflineQuestionsMessage);
    }
    Error.throwWithStackTrace(error, stackTrace);
  }

  static bool _isNetworkFailure(Object error) {
    final exception = AppException.fromError(error);
    return exception is Network || exception is Timeout;
  }
}
