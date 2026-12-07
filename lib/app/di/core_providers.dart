import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

@immutable
class CoreProviderConfig {
  const CoreProviderConfig({required this.useFakes});

  final bool useFakes;
}

List<SingleChildWidget> coreProviders({required bool useFakes}) {
  return <SingleChildWidget>[
    Provider<CoreProviderConfig>.value(
      value: CoreProviderConfig(useFakes: useFakes),
    ),
  ];
}
