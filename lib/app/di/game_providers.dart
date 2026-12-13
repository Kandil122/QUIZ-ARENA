import 'package:dio/dio.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../data/remote/trivia/trivia_api.dart';
import '../../data/repositories/fake_trivia_repository.dart';
import '../../data/repositories/trivia_repository_impl.dart';
import '../../domain/repositories/question_cache_dao.dart';
import '../../domain/repositories/trivia_repository.dart';
import 'provider_bindings.dart';

/// Owner: Member B. Fakes for the game area; the real ones are added when
/// the DI is switched from fakes to real (A-13).
List<SingleChildWidget> _gameFakes() => <SingleChildWidget>[
  Provider<TriviaRepository>(create: (_) => FakeTriviaRepository()),
];

List<SingleChildWidget> _gameReal() => <SingleChildWidget>[
  Provider<TriviaRepository>(
    create: (context) => TriviaRepositoryImpl(
      api: TriviaApi(context.read<Dio>()),
      cache: context.read<QuestionCacheDao>(),
    ),
  ),
];

List<SingleChildWidget> gameProviders({
  required bool useFakes,
  required ProviderBindings bindings,
}) => <SingleChildWidget>[
  ...(useFakes ? _gameFakes() : _gameReal()),
  ...bindings.select(useFakes: useFakes),
];
