import 'package:flutter/foundation.dart';

enum AppEnvironment { dev, prod }

@immutable
class EnvConfig {
  const EnvConfig({
    required this.environment,
    required this.baseUrl,
    required this.connectTimeout,
    required this.sendTimeout,
    required this.receiveTimeout,
    required this.headers,
    required this.enableHttpLogging,
  });

  static const EnvConfig development = EnvConfig(
    environment: AppEnvironment.dev,
    baseUrl: 'https://opentdb.com/api.php',
    connectTimeout: Duration(seconds: 10),
    sendTimeout: Duration(seconds: 10),
    receiveTimeout: Duration(seconds: 20),
    headers: <String, String>{'Accept': 'application/json'},
    enableHttpLogging: true,
  );

  static const EnvConfig production = EnvConfig(
    environment: AppEnvironment.prod,
    baseUrl: 'https://opentdb.com/api.php',
    connectTimeout: Duration(seconds: 15),
    sendTimeout: Duration(seconds: 15),
    receiveTimeout: Duration(seconds: 30),
    headers: <String, String>{'Accept': 'application/json'},
    enableHttpLogging: false,
  );

  final AppEnvironment environment;
  final String baseUrl;
  final Duration connectTimeout;
  final Duration sendTimeout;
  final Duration receiveTimeout;
  final Map<String, String> headers;
  final bool enableHttpLogging;

  factory EnvConfig.fromEnvironment({String? environment}) {
    final value =
        environment ?? const String.fromEnvironment('ENV', defaultValue: 'dev');
    return switch (value) {
      'dev' => development,
      'prod' => production,
      _ => throw ArgumentError.value(
        value,
        'ENV',
        'Expected either "dev" or "prod".',
      ),
    };
  }
}
