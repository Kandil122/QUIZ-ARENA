import 'package:dio/dio.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../core/config/env_config.dart';
import '../../core/connectivity/connectivity_service.dart';
import '../../core/network/dio_client.dart';
import 'provider_bindings.dart';

List<SingleChildWidget> coreProviders({
  required bool useFakes,
  required ProviderBindings bindings,
  required EnvConfig envConfig,
}) => <SingleChildWidget>[
  Provider<EnvConfig>.value(value: envConfig),
  Provider<ConnectivityService>(
    create: (_) =>
        useFakes ? ConnectivityService.fakeOnline() : ConnectivityService(),
  ),
  Provider<Dio>(
    lazy: false,
    create: (context) => createDioClient(context.read<EnvConfig>()),
    dispose: (_, client) => client.close(),
  ),
  ...bindings.select(useFakes: useFakes),
];
