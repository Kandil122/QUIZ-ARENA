import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

@immutable
class GameProviderConfig {
  const GameProviderConfig({required this.useFakes});

  final bool useFakes;
}

List<SingleChildWidget> gameProviders({required bool useFakes}) {
  return <SingleChildWidget>[
    Provider<GameProviderConfig>.value(
      value: GameProviderConfig(useFakes: useFakes),
    ),
  ];
}
