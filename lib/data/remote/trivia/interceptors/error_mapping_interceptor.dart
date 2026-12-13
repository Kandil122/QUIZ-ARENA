import 'package:dio/dio.dart';

import '../../../../core/errors/app_exception.dart';

class ErrorMappingInterceptor extends Interceptor {
  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final exception = response.requestOptions.uri.path.endsWith('/api.php')
        ? _exceptionForCode(_responseCode(response.data))
        : null;
    if (exception == null) {
      handler.next(response);
      return;
    }

    handler.reject(
      DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
        error: exception,
      ),
    );
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.error is AppException) {
      handler.next(err);
      return;
    }

    handler.next(err.copyWith(error: AppException.fromError(err)));
  }

  AppException? _exceptionForCode(int? code) => switch (code) {
    1 => const NoResults('No questions matched those settings.'),
    2 => const InvalidParameter('The trivia request parameters are invalid.'),
    5 => const RateLimit(),
    _ => null,
  };

  int? _responseCode(dynamic data) {
    if (data is Map) {
      final code = data['response_code'];
      if (code is int) return code;
      if (code is String) return int.tryParse(code);
    }
    return null;
  }
}
