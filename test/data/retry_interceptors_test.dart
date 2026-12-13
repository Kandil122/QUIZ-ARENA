import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart' as app_errors;
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/error_mapping_interceptor.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/request_spacing_interceptor.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/retry_interceptor.dart';

void main() {
  test('Open Trivia DB requests are spaced at least five seconds apart', () {
    fakeAsync((async) {
      void pump() {
        async.elapse(Duration.zero);
        async.flushMicrotasks();
      }

      final requestTimes = <Duration>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
      dio.httpClientAdapter = _DataAdapter((_) {
        requestTimes.add(async.elapsed);
        return <String, dynamic>{'response_code': 0};
      });
      dio.interceptors.add(
        RequestSpacingInterceptor(
          now: () =>
              DateTime.fromMillisecondsSinceEpoch(async.elapsed.inMilliseconds),
        ),
      );

      dio.get<dynamic>('/api.php');
      pump();
      expect(requestTimes, <Duration>[Duration.zero]);

      dio.get<dynamic>('/api.php');
      pump();
      async.elapse(const Duration(milliseconds: 4999));
      pump();
      expect(requestTimes, <Duration>[Duration.zero]);

      async.elapse(const Duration(milliseconds: 1));
      pump();
      expect(requestTimes, <Duration>[
        Duration.zero,
        const Duration(seconds: 5),
      ]);
    });
  });

  test('response code 5 retries with one- then two-second delays', () {
    fakeAsync((async) {
      void pump() {
        async.elapse(Duration.zero);
        async.flushMicrotasks();
      }

      final requestTimes = <Duration>[];
      var attempts = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
      dio.httpClientAdapter = _DataAdapter((_) {
        requestTimes.add(async.elapsed);
        attempts++;
        return <String, dynamic>{
          'response_code': attempts < 3 ? 5 : 0,
          'results': <dynamic>[],
        };
      });
      dio.interceptors.addAll(<Interceptor>[
        RetryInterceptor(dio: dio),
        ErrorMappingInterceptor(),
      ]);

      dio.get<dynamic>('/api.php');
      pump();
      expect(requestTimes, <Duration>[Duration.zero]);

      async.elapse(const Duration(milliseconds: 999));
      pump();
      expect(requestTimes, <Duration>[Duration.zero]);
      async.elapse(const Duration(milliseconds: 1));
      pump();
      expect(requestTimes, <Duration>[
        Duration.zero,
        const Duration(seconds: 1),
      ]);

      async.elapse(const Duration(seconds: 2));
      pump();
      expect(requestTimes, <Duration>[
        Duration.zero,
        const Duration(seconds: 1),
        const Duration(seconds: 3),
      ]);
    });
  });

  test('retry is limited to three total attempts', () async {
    var attempts = 0;
    final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
    dio.httpClientAdapter = _DataAdapter((_) {
      attempts++;
      return <String, dynamic>{'response_code': 5};
    });
    dio.interceptors.addAll(<Interceptor>[
      RetryInterceptor(dio: dio, baseDelay: Duration.zero),
      ErrorMappingInterceptor(),
    ]);

    try {
      await dio.get<dynamic>('/api.php');
      fail('Expected rate-limit error.');
    } on DioException catch (error) {
      expect(AppException.fromError(error), isA<RateLimit>());
    }

    expect(attempts, 3);
  });

  test('timeouts, HTTP 429 and 5xx errors are retried', () async {
    final cases = <String, ResponseBody Function(RequestOptions, int)>{
      'timeout': (options, attempt) {
        if (attempt == 1) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
          );
        }
        return _jsonResponse(200, <String, dynamic>{'ok': true});
      },
      'HTTP 429': (_, attempt) => _jsonResponse(
        attempt == 1 ? 429 : 200,
        <String, dynamic>{'ok': true},
      ),
      'HTTP 5xx': (_, attempt) => _jsonResponse(
        attempt == 1 ? 503 : 200,
        <String, dynamic>{'ok': true},
      ),
    };

    for (final entry in cases.entries) {
      var attempts = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
      dio.httpClientAdapter = _FlakyAdapter((options, _) {
        attempts++;
        return entry.value(options, attempts);
      });
      dio.interceptors.addAll(<Interceptor>[
        RetryInterceptor(dio: dio, baseDelay: Duration.zero),
        ErrorMappingInterceptor(),
      ]);

      final response = await dio.get<dynamic>('/api.php');

      expect(response.statusCode, 200, reason: entry.key);
      expect(attempts, 2, reason: entry.key);
    }
  });

  test('response codes 1, 2 and 5 map to friendly app exceptions', () async {
    final cases = <int, Type>{1: NoResults, 2: InvalidParameter, 5: RateLimit};

    for (final entry in cases.entries) {
      final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
      dio.httpClientAdapter = _DataAdapter(
        (_) => <String, dynamic>{'response_code': entry.key},
      );
      dio.interceptors.add(ErrorMappingInterceptor());

      try {
        await dio.get<dynamic>('/api.php');
        fail('Expected code ${entry.key} to be mapped.');
      } on DioException catch (error) {
        final exception = AppException.fromError(error);
        expect(exception.runtimeType, entry.value);
        expect(exception.message, isNot(contains('response_code')));
      }
    }
  });

  test('Dio failures map to safe app exception types', () async {
    final cases = <DioExceptionType, AppException Function()>{
      DioExceptionType.connectionTimeout: app_errors.Timeout.new,
      DioExceptionType.sendTimeout: app_errors.Timeout.new,
      DioExceptionType.receiveTimeout: app_errors.Timeout.new,
      DioExceptionType.badCertificate: Network.new,
      DioExceptionType.connectionError: Network.new,
      DioExceptionType.cancel: Network.new,
      DioExceptionType.unknown: Network.new,
    };

    for (final entry in cases.entries) {
      final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
      dio.httpClientAdapter = _ErrorAdapter(
        DioException(
          requestOptions: RequestOptions(path: '/api.php'),
          type: entry.key,
          error: 'raw transport details',
        ),
      );
      dio.interceptors.add(ErrorMappingInterceptor());

      try {
        await dio.get<dynamic>('/api.php');
        fail('Expected ${entry.key} to fail.');
      } on DioException catch (error) {
        final exception = AppException.fromError(error);
        expect(exception.runtimeType, entry.value().runtimeType);
        expect(exception.message, isNot(contains('raw transport details')));
      }
    }

    for (final entry in <int, AppException Function()>{
      429: RateLimit.new,
      500: Server.new,
    }.entries) {
      final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
      dio.httpClientAdapter = _ErrorAdapter(
        DioException(
          requestOptions: RequestOptions(path: '/api.php'),
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: '/api.php'),
            statusCode: entry.key,
          ),
        ),
      );
      dio.interceptors.add(ErrorMappingInterceptor());

      try {
        await dio.get<dynamic>('/api.php');
        fail('Expected HTTP ${entry.key} to fail.');
      } on DioException catch (error) {
        expect(
          AppException.fromError(error).runtimeType,
          entry.value().runtimeType,
        );
      }
    }
  });
}

class _DataAdapter implements HttpClientAdapter {
  _DataAdapter(this._data);

  final Map<String, dynamic> Function(RequestOptions options) _data;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode(_data(options)),
    200,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

class _FlakyAdapter implements HttpClientAdapter {
  _FlakyAdapter(this._response);

  final ResponseBody Function(RequestOptions options, int attempt) _response;
  int _attempt = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => _response(options, ++_attempt);

  @override
  void close({bool force = false}) {}
}

class _ErrorAdapter implements HttpClientAdapter {
  _ErrorAdapter(this._error);

  final DioException _error;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    throw _error;
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
