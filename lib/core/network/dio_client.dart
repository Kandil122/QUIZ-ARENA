import 'package:dio/dio.dart';

import '../../data/remote/trivia/interceptors/dev_logging_interceptor.dart';
import '../../data/remote/trivia/interceptors/error_mapping_interceptor.dart';
import '../../data/remote/trivia/interceptors/request_spacing_interceptor.dart';
import '../../data/remote/trivia/interceptors/retry_interceptor.dart';
import '../../data/remote/trivia/interceptors/token_interceptor.dart';
import '../../data/remote/trivia/interceptors/trivia_token_store.dart';
import '../config/env_config.dart';

Dio createDioClient(EnvConfig config) {
  final client = Dio(
    BaseOptions(
      baseUrl: config.baseUrl,
      connectTimeout: config.connectTimeout,
      sendTimeout: config.sendTimeout,
      receiveTimeout: config.receiveTimeout,
      headers: config.headers,
    ),
  );

  if (config.enableHttpLogging) {
    client.interceptors.add(DevLoggingInterceptor());
  }

  final requestSpacing = RequestSpacingInterceptor();
  client.interceptors.addAll(<Interceptor>[
    RetryInterceptor(dio: client),
    ErrorMappingInterceptor(),
  ]);
  client.interceptors.add(
    TokenInterceptor(
      store: TriviaTokenStore(),
      dio: client,
      requestSpacing: requestSpacing,
    ),
  );
  client.interceptors.add(requestSpacing);

  return client;
}
