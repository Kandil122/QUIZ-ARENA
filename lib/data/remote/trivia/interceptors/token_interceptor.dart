import 'package:dio/dio.dart';

import 'request_spacing_interceptor.dart';
import 'trivia_token_store.dart';

class TokenInterceptor extends Interceptor {
  TokenInterceptor({
    required this.store,
    required this.dio,
    Dio? renewalDio,
    RequestSpacingInterceptor? requestSpacing,
  }) : _renewalDio =
           renewalDio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 10),
             ),
           ) {
    if (renewalDio == null && requestSpacing != null) {
      _renewalDio.interceptors.add(requestSpacing);
    }
  }

  final TriviaTokenStore store;
  final Dio dio;
  final Dio _renewalDio;

  static const String tokenEndpoint = 'https://opentdb.com/api_token.php';
  static const String _retryKey = 'opentdb_token_retry';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isQuestionRequest(options)) {
      handler.next(options);
      return;
    }

    final token = await store.getToken();
    if (token != null && token.isNotEmpty) {
      options.queryParameters = <String, dynamic>{
        ...options.queryParameters,
        'token': token,
      };
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    if (!_isQuestionRequest(response.requestOptions)) {
      handler.next(response);
      return;
    }

    final code = _responseCode(response.data);
    if ((code != 3 && code != 4) ||
        response.requestOptions.extra[_retryKey] == true) {
      handler.next(response);
      return;
    }

    final oldToken = await store.getToken();
    final renewedToken = code == 3
        ? await _requestToken()
        : await _resetToken(oldToken);

    if (renewedToken == null) {
      handler.next(response);
      return;
    }

    await store.saveToken(renewedToken);
    final retryOptions = response.requestOptions;
    retryOptions.extra[_retryKey] = true;
    retryOptions.queryParameters = <String, dynamic>{
      ...retryOptions.queryParameters,
      'token': renewedToken,
    };

    try {
      final retry = await dio.fetch<dynamic>(retryOptions);
      handler.resolve(retry);
    } on DioException catch (error) {
      handler.reject(error);
    }
  }

  Future<String?> _requestToken() async {
    final response = await _renewalDio.get<dynamic>(
      tokenEndpoint,
      queryParameters: <String, dynamic>{'command': 'request'},
    );
    if (_responseCode(response.data) == 0) {
      return _tokenFromData(response.data);
    }
    return null;
  }

  Future<String?> _resetToken(String? token) async {
    if (token == null || token.isEmpty) {
      return _requestToken();
    }

    final response = await _renewalDio.get<dynamic>(
      tokenEndpoint,
      queryParameters: <String, dynamic>{'command': 'reset', 'token': token},
    );
    if (_responseCode(response.data) == 0) {
      return _tokenFromData(response.data) ?? token;
    }
    return null;
  }

  int? _responseCode(dynamic data) {
    if (data is Map) {
      final code = data['response_code'];
      if (code is int) {
        return code;
      }
      if (code is String) {
        return int.tryParse(code);
      }
    }
    return null;
  }

  String? _tokenFromData(dynamic data) {
    if (data is Map) {
      final token = data['token'];
      if (token is String && token.isNotEmpty) {
        return token;
      }
    }
    return null;
  }

  bool _isQuestionRequest(RequestOptions options) =>
      options.uri.path.endsWith('/api.php');
}
