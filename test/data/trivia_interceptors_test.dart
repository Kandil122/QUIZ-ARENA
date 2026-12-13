import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/token_interceptor.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/trivia_token_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('token survives app restart', () async {
    final firstPreferences = await SharedPreferences.getInstance();
    final firstStore = TriviaTokenStore(preferences: firstPreferences);
    await firstStore.saveToken('saved-token');

    final secondPreferences = await SharedPreferences.getInstance();
    final secondStore = TriviaTokenStore(preferences: secondPreferences);

    expect(await secondStore.getToken(), 'saved-token');
  });

  test('token is attached to question requests', () async {
    final store = TriviaTokenStore(
      preferences: await SharedPreferences.getInstance(),
    );
    await store.saveToken('attached-token');

    final mainDio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
    final adapter = _DataAdapter(
      (options) => <String, dynamic>{
        'response_code': 0,
        'token_seen': options.queryParameters['token'],
        'results': <dynamic>[],
      },
    );
    mainDio.httpClientAdapter = adapter;
    mainDio.interceptors.add(TokenInterceptor(store: store, dio: mainDio));

    final response = await mainDio.get<dynamic>(
      '/api.php',
      queryParameters: <String, dynamic>{'amount': 10},
    );

    expect(response.data['token_seen'], 'attached-token');
  });

  test('code 3 requests a new token and retries once', () async {
    final store = TriviaTokenStore(
      preferences: await SharedPreferences.getInstance(),
    );
    final mainDio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
    var questionRequests = 0;
    mainDio.httpClientAdapter = _DataAdapter((options) {
      questionRequests++;
      return questionRequests == 1
          ? <String, dynamic>{'response_code': 3}
          : <String, dynamic>{
              'response_code': 0,
              'results': <dynamic>[],
              'token_seen': options.queryParameters['token'],
            };
    });

    var renewalRequests = 0;
    final renewalDio = Dio();
    renewalDio.httpClientAdapter = _DataAdapter((options) {
      renewalRequests++;
      return <String, dynamic>{'response_code': 0, 'token': 'new-token'};
    });
    mainDio.interceptors.add(
      TokenInterceptor(store: store, dio: mainDio, renewalDio: renewalDio),
    );

    final response = await mainDio.get<dynamic>('/api.php');

    expect(response.data['response_code'], 0);
    expect(response.data['token_seen'], 'new-token');
    expect(questionRequests, 2);
    expect(renewalRequests, 1);
  });

  test('code 4 resets the token and retries successfully once', () async {
    final store = TriviaTokenStore(
      preferences: await SharedPreferences.getInstance(),
    );
    await store.saveToken('expired-token');
    final mainDio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
    var questionRequests = 0;
    mainDio.httpClientAdapter = _DataAdapter((options) {
      questionRequests++;
      return questionRequests == 1
          ? <String, dynamic>{'response_code': 4}
          : <String, dynamic>{
              'response_code': 0,
              'results': <dynamic>[],
              'token_seen': options.queryParameters['token'],
            };
    });

    var resetRequests = 0;
    final renewalDio = Dio();
    renewalDio.httpClientAdapter = _DataAdapter((options) {
      resetRequests++;
      expect(options.queryParameters['command'], 'reset');
      expect(options.queryParameters['token'], 'expired-token');
      return <String, dynamic>{'response_code': 0, 'token': 'reset-token'};
    });
    mainDio.interceptors.add(
      TokenInterceptor(store: store, dio: mainDio, renewalDio: renewalDio),
    );

    final response = await mainDio.get<dynamic>('/api.php');

    expect(response.data['response_code'], 0);
    expect(response.data['token_seen'], 'reset-token');
    expect(questionRequests, 2);
    expect(resetRequests, 1);
  });

  test('code 4 never retries more than once', () async {
    final store = TriviaTokenStore(
      preferences: await SharedPreferences.getInstance(),
    );
    await store.saveToken('expired-token');
    final mainDio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
    var questionRequests = 0;
    mainDio.httpClientAdapter = _DataAdapter((options) {
      questionRequests++;
      return <String, dynamic>{'response_code': 4};
    });

    var resetRequests = 0;
    final renewalDio = Dio();
    renewalDio.httpClientAdapter = _DataAdapter((options) {
      resetRequests++;
      return <String, dynamic>{'response_code': 0, 'token': 'reset-token'};
    });
    mainDio.interceptors.add(
      TokenInterceptor(store: store, dio: mainDio, renewalDio: renewalDio),
    );

    final response = await mainDio.get<dynamic>('/api.php');

    expect(response.data['response_code'], 4);
    expect(questionRequests, 2);
    expect(resetRequests, 1);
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
  ) async {
    final data = jsonEncode(_data(options));
    return ResponseBody.fromString(
      data,
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
