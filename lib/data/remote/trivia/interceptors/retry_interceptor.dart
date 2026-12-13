import 'package:dio/dio.dart';

class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required this.dio,
    this.maxAttempts = 3,
    this.baseDelay = const Duration(seconds: 1),
  }) : assert(maxAttempts > 0),
       assert(!baseDelay.isNegative);

  final Dio dio;
  final int maxAttempts;
  final Duration baseDelay;

  static const String _attemptKey = 'opentdb_retry_attempt';

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    if (!response.requestOptions.uri.path.endsWith('/api.php') ||
        _responseCode(response.data) != 5 ||
        !_canRetry(response.requestOptions)) {
      handler.next(response);
      return;
    }

    try {
      await _waitAndIncrement(response.requestOptions);
      handler.resolve(await dio.fetch<dynamic>(response.requestOptions));
    } on DioException catch (error) {
      handler.reject(error);
    }
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (!_isRetryable(err) || !_canRetry(err.requestOptions)) {
      handler.next(err);
      return;
    }

    try {
      await _waitAndIncrement(err.requestOptions);
      handler.resolve(await dio.fetch<dynamic>(err.requestOptions));
    } on DioException catch (error) {
      handler.reject(error);
    }
  }

  bool _canRetry(RequestOptions options) =>
      (options.extra[_attemptKey] as int? ?? 0) < maxAttempts - 1;

  Future<void> _waitAndIncrement(RequestOptions options) async {
    final attempt = options.extra[_attemptKey] as int? ?? 0;
    options.extra[_attemptKey] = attempt + 1;
    await Future<void>.delayed(baseDelay * (1 << attempt));
  }

  bool _isRetryable(DioException error) {
    final statusCode = error.response?.statusCode;
    return error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        statusCode == 429 ||
        (statusCode != null && statusCode >= 500);
  }

  int? _responseCode(dynamic data) {
    if (data is Map) {
      final code = data['response_code'];
      if (code is int) return code;
      if (code is String) return int.tryParse(code);
    }
    return null;
  }
}
