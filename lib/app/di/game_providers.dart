import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../data/repositories/fake_trivia_repository.dart';
import '../../domain/repositories/trivia_repository.dart';
import 'provider_bindings.dart';

/// Owner: Member B. Fakes for the game area; the real ones are added when
/// the DI is switched from fakes to real (A-13).
List<SingleChildWidget> _gameFakes() => <SingleChildWidget>[
  Provider<TriviaRepository>(create: (_) => FakeTriviaRepository()),
];

List<SingleChildWidget> gameProviders({
  required bool useFakes,
  required ProviderBindings bindings,
}) => <SingleChildWidget>[
  if (useFakes) ..._gameFakes(),
  ...bindings.select(useFakes: useFakes),
];
