import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

@immutable
class DataProviderConfig {
  const DataProviderConfig({required this.useFakes});

  final bool useFakes;
}

List<SingleChildWidget> dataProviders({required bool useFakes}) {
  return <SingleChildWidget>[
    Provider<DataProviderConfig>.value(
      value: DataProviderConfig(useFakes: useFakes),
    ),
  ];
}
