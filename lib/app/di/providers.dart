import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../core/config/env_config.dart';
import 'core_providers.dart';
import 'data_providers.dart';
import 'game_providers.dart';
import 'provider_bindings.dart';
import 'social_providers.dart';

@immutable
class AppDependencyConfig {
  const AppDependencyConfig({
    this.useCoreFakes = true,
    this.useGameFakes = true,
    this.useDataFakes = true,
    this.useSocialFakes = true,
    this.coreBindings = const ProviderBindings.empty(),
    this.gameBindings = const ProviderBindings.empty(),
    this.dataBindings = const ProviderBindings.empty(),
    this.socialBindings = const ProviderBindings.empty(),
  });

  const AppDependencyConfig.allFakes()
    : useCoreFakes = true,
      useGameFakes = true,
      useDataFakes = true,
      useSocialFakes = true,
      coreBindings = const ProviderBindings.empty(),
      gameBindings = const ProviderBindings.empty(),
      dataBindings = const ProviderBindings.empty(),
      socialBindings = const ProviderBindings.empty();

  const AppDependencyConfig.allReal()
    : useCoreFakes = false,
      useGameFakes = false,
      useDataFakes = false,
      useSocialFakes = false,
      coreBindings = const ProviderBindings.empty(),
      gameBindings = const ProviderBindings.empty(),
      dataBindings = const ProviderBindings.empty(),
      socialBindings = const ProviderBindings.empty();

  final bool useCoreFakes;
  final bool useGameFakes;
  final bool useDataFakes;
  final bool useSocialFakes;
  final ProviderBindings coreBindings;
  final ProviderBindings gameBindings;
  final ProviderBindings dataBindings;
  final ProviderBindings socialBindings;

  bool get useFakes =>
      useCoreFakes && useGameFakes && useDataFakes && useSocialFakes;
}

List<SingleChildWidget> buildAppProviders(
  AppDependencyConfig config, {
  EnvConfig envConfig = EnvConfig.development,
}) {
  return <SingleChildWidget>[
    Provider<AppDependencyConfig>.value(value: config),
    ...coreProviders(
      useFakes: config.useCoreFakes,
      bindings: config.coreBindings,
      envConfig: envConfig,
    ),
    ...socialProviders(
      useFakes: config.useSocialFakes,
      bindings: config.socialBindings,
    ),
    ...dataProviders(
      useFakes: config.useDataFakes,
      bindings: config.dataBindings,
    ),
    ...gameProviders(
      useFakes: config.useGameFakes,
      bindings: config.gameBindings,
    ),
    // C-16: after the game providers, because it reads TriviaRepository.
    ...dailyChallengeProviders(useFakes: config.useDataFakes),
  ];
}
