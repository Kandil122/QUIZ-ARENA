import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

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
    client.interceptors.add(
      LogInterceptor(
        requestHeader: true,
        requestBody: true,
        responseBody: true,
        logPrint: (message) => debugPrint(message.toString()),
      ),
    );
  }

  return client;
}
