import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../data/repositories/fake_local_data.dart';
import '../../data/repositories/fake_match_repository.dart';
import '../../data/repositories/fake_pack_repository.dart';
import '../../data/repositories/fake_pending_score_queue.dart';
import '../../data/repositories/fake_question_cache_dao.dart';
import '../../domain/models/pending_score.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/pack_repository.dart';
import '../../domain/repositories/pending_score_queue.dart';
import '../../domain/repositories/question_cache_dao.dart';
import 'provider_bindings.dart';

/// Owner: Member C. In-memory fakes for the local data area; the real
/// SQLite versions are added when the DI is switched to real (A-13).
List<SingleChildWidget> _dataFakes() => <SingleChildWidget>[
  Provider<QuestionCacheDao>(
    create: (_) => FakeQuestionCacheDao(
      categories: fakeCachedCategories,
      questions: fakeCachedQuestions,
    ),
  ),
  Provider<PendingScoreQueue>(
    create: (_) =>
        FakePendingScoreQueue(initial: <PendingScore>[buildFakePendingScore()]),
    dispose: (_, queue) => (queue as FakePendingScoreQueue).dispose(),
  ),
  ProxyProvider<PendingScoreQueue, MatchRepository>(
    update: (_, queue, previous) =>
        previous ?? FakeMatchRepository(pendingScores: queue),
  ),
  Provider<PackRepository>(create: (_) => FakePackRepository()),
];

List<SingleChildWidget> dataProviders({
  required bool useFakes,
  required ProviderBindings bindings,
}) => <SingleChildWidget>[
  if (useFakes) ..._dataFakes(),
  ...bindings.select(useFakes: useFakes),
];
