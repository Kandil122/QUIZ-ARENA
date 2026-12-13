import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/di/providers.dart';
import 'package:quiz_arena/core/config/env_config.dart';
import 'package:quiz_arena/core/network/dio_client.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/dev_logging_interceptor.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/error_mapping_interceptor.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/request_spacing_interceptor.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/retry_interceptor.dart';
import 'package:quiz_arena/data/remote/trivia/interceptors/token_interceptor.dart';

void main() {
  test('development config contains API settings and enables HTTP logs', () {
    final config = EnvConfig.fromEnvironment(environment: 'dev');

    expect(config.environment, AppEnvironment.dev);
    expect(config.baseUrl, 'https://opentdb.com/api.php');
    expect(config.connectTimeout, const Duration(seconds: 10));
    expect(config.sendTimeout, const Duration(seconds: 10));
    expect(config.receiveTimeout, const Duration(seconds: 20));
    expect(config.headers['Accept'], 'application/json');
    expect(config.enableHttpLogging, isTrue);
  });

  test('production config disables HTTP logs', () {
    final config = EnvConfig.fromEnvironment(environment: 'prod');

    expect(config.environment, AppEnvironment.prod);
    expect(config.baseUrl, 'https://opentdb.com/api.php');
    expect(config.connectTimeout, const Duration(seconds: 15));
    expect(config.sendTimeout, const Duration(seconds: 15));
    expect(config.receiveTimeout, const Duration(seconds: 30));
    expect(config.headers['Accept'], 'application/json');
    expect(config.enableHttpLogging, isFalse);
  });

  test('rejects unknown environments', () {
    expect(
      () => EnvConfig.fromEnvironment(environment: 'staging'),
      throwsArgumentError,
    );
  });

  test('Dio registers interceptors in order and logs only in development', () {
    final production = createDioClient(EnvConfig.production);
    expect(
      production.interceptors
          .skip(1)
          .map((interceptor) => interceptor.runtimeType),
      <Type>[
        RetryInterceptor,
        ErrorMappingInterceptor,
        TokenInterceptor,
        RequestSpacingInterceptor,
      ],
    );
    production.close();

    final development = createDioClient(EnvConfig.development);
    expect(
      development.interceptors.skip(1).first,
      isA<DevLoggingInterceptor>(),
    );
    expect(
      development.interceptors
          .skip(2)
          .map((interceptor) => interceptor.runtimeType),
      <Type>[
        RetryInterceptor,
        ErrorMappingInterceptor,
        TokenInterceptor,
        RequestSpacingInterceptor,
      ],
    );
    development.close();
  });

  testWidgets('DI provides one configured production Dio without logging', (
    tester,
  ) async {
    late Dio firstClient;
    late Dio secondClient;
    const config = EnvConfig.production;

    await tester.pumpWidget(
      MultiProvider(
        providers: buildAppProviders(
          const AppDependencyConfig.allFakes(),
          envConfig: config,
        ),
        child: Builder(
          builder: (context) {
            firstClient = context.read<Dio>();
            secondClient = context.read<Dio>();
            expect(context.read<EnvConfig>(), same(config));
            return const SizedBox();
          },
        ),
      ),
    );

    expect(identical(firstClient, secondClient), isTrue);
    expect(firstClient.options.baseUrl, config.baseUrl);
    expect(firstClient.options.connectTimeout, config.connectTimeout);
    expect(firstClient.options.sendTimeout, config.sendTimeout);
    expect(firstClient.options.receiveTimeout, config.receiveTimeout);
    expect(firstClient.options.headers['Accept'], 'application/json');
    expect(firstClient.interceptors.whereType<LogInterceptor>(), isEmpty);
  });
}
