import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class DevLoggingInterceptor extends Interceptor {
  DevLoggingInterceptor();

  static const String _stopwatchKey = 'dev_logging_stopwatch';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_stopwatchKey] = Stopwatch()..start();
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _log(response.requestOptions, response.statusCode);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _log(err.requestOptions, err.response?.statusCode);
    handler.next(err);
  }

  void _log(RequestOptions options, int? statusCode) {
    final stopwatch = options.extra[_stopwatchKey] as Stopwatch?;
    stopwatch?.stop();
    final duration = stopwatch?.elapsedMilliseconds;
    debugPrint(
      '${options.method} ${options.uri} '
      'status=$statusCode duration=${duration ?? 0}ms',
    );
  }
}
