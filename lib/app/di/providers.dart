import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'core_providers.dart';
import 'data_providers.dart';
import 'game_providers.dart';
import 'social_providers.dart';

@immutable
class AppDependencyConfig {
  const AppDependencyConfig({
    required this.useCoreFakes,
    required this.useGameFakes,
    required this.useDataFakes,
    required this.useSocialFakes,
  });

  const AppDependencyConfig.allFakes()
    : useCoreFakes = true,
      useGameFakes = true,
      useDataFakes = true,
      useSocialFakes = true;

  const AppDependencyConfig.allReal()
    : useCoreFakes = false,
      useGameFakes = false,
      useDataFakes = false,
      useSocialFakes = false;

  final bool useCoreFakes;
  final bool useGameFakes;
  final bool useDataFakes;
  final bool useSocialFakes;

  bool get useFakes =>
      useCoreFakes && useGameFakes && useDataFakes && useSocialFakes;
}

List<SingleChildWidget> buildAppProviders(AppDependencyConfig config) {
  return <SingleChildWidget>[
    Provider<AppDependencyConfig>.value(value: config),
    ...coreProviders(useFakes: config.useCoreFakes),
    ...gameProviders(useFakes: config.useGameFakes),
    ...dataProviders(useFakes: config.useDataFakes),
    ...socialProviders(useFakes: config.useSocialFakes),
  ];
}
