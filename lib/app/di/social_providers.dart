import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

@immutable
class SocialProviderConfig {
  const SocialProviderConfig({required this.useFakes});

  final bool useFakes;
}

List<SingleChildWidget> socialProviders({required bool useFakes}) {
  return <SingleChildWidget>[
    Provider<SocialProviderConfig>.value(
      value: SocialProviderConfig(useFakes: useFakes),
    ),
  ];
}
