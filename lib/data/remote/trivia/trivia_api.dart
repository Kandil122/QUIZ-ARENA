import 'package:dio/dio.dart';

import '../../../core/errors/app_exception.dart';
import '../../../domain/models/category.dart';
import '../../../domain/models/question.dart';

class TriviaApi {
  TriviaApi(this._dio);

  static const String categoriesEndpoint =
      'https://opentdb.com/api_category.php';
  static const String tokenEndpoint = 'https://opentdb.com/api_token.php';

  final Dio _dio;
  Map<String, int>? _categoryIdsByName;

  Future<List<Category>> fetchCategories() async {
    final response = await _dio.get<dynamic>(categoriesEndpoint);
    final data = _object(response.data, 'category response');
    final values = data['trivia_categories'];
    if (values is! List) {
      throw const FormatException('Trivia categories are missing.');
    }

    final categories = values
        .map((value) => Category.fromJson(_object(value, 'category')))
        .toList(growable: false);
    _categoryIdsByName = <String, int>{
      for (final category in categories)
        _categoryKey(category.name): category.id,
    };
    return categories;
  }

  Future<List<Question>> fetchQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async {
    if (amount < 1) {
      throw ArgumentError.value(amount, 'amount', 'Must be greater than zero.');
    }

    if (categoryId == null && _categoryIdsByName == null) {
      await fetchCategories();
    }

    final queryParameters = <String, dynamic>{
      'amount': amount,
      'type': 'multiple',
      'encode': 'url3986',
    };
    if (categoryId != null) queryParameters['category'] = categoryId;
    if (difficulty != null) queryParameters['difficulty'] = difficulty;
    final response = await _dio.get<dynamic>(
      _questionsPath,
      queryParameters: queryParameters,
    );
    final data = _object(response.data, 'question response');
    _throwForResponseCode(data['response_code']);
    final values = data['results'];
    if (values is! List) {
      throw const FormatException('Trivia questions are missing.');
    }

    return values
        .map((value) {
          final question = _object(value, 'question');
          final returnedCategory = _decode(question['category'], 'category');
          final resolvedCategoryId =
              categoryId ?? _categoryIdsByName?[_categoryKey(returnedCategory)];
          if (resolvedCategoryId == null) {
            throw FormatException(
              'Unknown trivia category "$returnedCategory".',
            );
          }
          return Question.fromJson(question, categoryId: resolvedCategoryId);
        })
        .toList(growable: false);
  }

  Future<String> requestToken() async {
    final response = await _dio.get<dynamic>(
      tokenEndpoint,
      queryParameters: const <String, String>{'command': 'request'},
    );
    final data = _object(response.data, 'token response');
    if (data['response_code'] != 0) {
      throw const Token('The trivia session token could not be created.');
    }
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw const FormatException('Trivia token is missing.');
    }
    return token;
  }

  Future<void> resetToken(String token) async {
    if (token.isEmpty) {
      throw ArgumentError.value(token, 'token', 'Must not be empty.');
    }

    final response = await _dio.get<dynamic>(
      tokenEndpoint,
      queryParameters: <String, String>{'command': 'reset', 'token': token},
    );
    if (_object(response.data, 'token response')['response_code'] != 0) {
      throw const Token('The trivia session token could not be reset.');
    }
  }

  String get _questionsPath {
    final baseUri = Uri.parse(_dio.options.baseUrl);
    return baseUri.path.endsWith('/api.php') ? '' : '${baseUri.origin}/api.php';
  }

  static Map<String, dynamic> _object(dynamic value, String field) {
    if (value is Map) {
      return value.map<String, dynamic>(
        (key, value) => MapEntry(key.toString(), value),
      );
    }
    throw FormatException('Invalid trivia $field.');
  }

  static String _decode(dynamic value, String field) {
    if (value is! String) {
      throw FormatException('Invalid trivia $field.');
    }
    return Uri.decodeComponent(value);
  }

  static String _categoryKey(String name) => name.trim().toLowerCase();

  static void _throwForResponseCode(dynamic value) {
    if (value == 0) return;
    if (value is! int) {
      throw const FormatException('Trivia response code is missing.');
    }

    switch (value) {
      case 1:
        throw const NoResults('No questions matched those settings.');
      case 2:
        throw const InvalidParameter(
          'The trivia request parameters are invalid.',
        );
      case 3:
      case 4:
        throw const Token('The trivia session token could not be renewed.');
      case 5:
        throw const RateLimit();
      default:
        throw const Server(
          'The trivia service returned an unexpected response.',
        );
    }
  }
}
