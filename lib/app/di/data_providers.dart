import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../core/connectivity/connectivity_service.dart';
import '../../core/errors/app_exception.dart';
import '../../data/local/app_database.dart';
import '../../data/local/daos/question_cache_dao_impl.dart';
import '../../data/repositories/daily_challenge_repository_impl.dart';
import '../../data/repositories/fake_daily_challenge_repository.dart';
import '../../data/repositories/fake_local_data.dart';
import '../../data/repositories/fake_match_repository.dart';
import '../../data/repositories/fake_pack_repository.dart';
import '../../data/repositories/fake_pending_score_queue.dart';
import '../../data/repositories/fake_question_cache_dao.dart';
import '../../data/repositories/match_repository_impl.dart';
import '../../data/repositories/pack_repository_impl.dart';
import '../../data/sync/pending_score_queue_impl.dart';
import '../../data/sync/pending_uploader.dart';
import '../../data/sync/sync_service.dart';
import '../../domain/models/pending_score.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/repositories/daily_challenge_repository.dart';
import '../../domain/repositories/leaderboard_repository.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/pack_repository.dart';
import '../../domain/repositories/pending_score_queue.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/question_cache_dao.dart';
import '../../domain/repositories/shared_pack_remote.dart';
import '../../domain/repositories/trivia_repository.dart';
import '../session/player_session.dart';
import 'provider_bindings.dart';

/// Owner: Member C. In-memory fakes for the local data area.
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

List<SingleChildWidget> _dataReal() => <SingleChildWidget>[
  Provider<QuestionCacheDao>(
    create: (_) => QuestionCacheDaoImpl(AppDatabase.instance),
  ),
  Provider<PendingScoreQueueImpl>(
    create: (context) => PendingScoreQueueImpl(
      AppDatabase.instance,
      uploader: RemotePendingUploader(
        leaderboards: context.read<LeaderboardRepository>(),
        challenges: context.read<ChallengeRepository>(),
      ).call,
    ),
    dispose: (_, queue) => queue.dispose(),
  ),
  ProxyProvider<PendingScoreQueueImpl, PendingScoreQueue>(
    update: (_, queue, _) => queue,
  ),
  Provider<SyncService>(
    lazy: false,
    create: (context) {
      final service = SyncService(
        queue: context.read<PendingScoreQueue>(),
        connectivity: context.read<ConnectivityService>().onConnectivityChanged,
      )..start();
      return service;
    },
    dispose: (_, service) => service.dispose(),
  ),
  ProxyProvider2<PendingScoreQueueImpl, SyncService, MatchRepository>(
    update: (_, queue, sync, _) => MatchRepositoryImpl(
      AppDatabase.instance,
      onPendingScoreSaved: (_) {
        unawaited(queue.refreshCount());
        unawaited(sync.onMatchSaved());
      },
    ),
  ),
  Provider<PackRepository>(
    create: (context) {
      final session = context.read<PlayerSession>();
      final profiles = context.read<ProfileRepository>();
      return PackRepositoryImpl(
        AppDatabase.instance,
        // Nullable read: sharing stays off until D-14's remote is provided.
        sharedPacks: context.read<SharedPackRemote?>(),
        currentAuthor: () => packAuthorFor(session, profiles),
      );
    },
  ),
];

/// The signed-in player who shares a pack (C-13). Guests have no profile
/// and cannot share, but they can still import.
Future<PackAuthor> packAuthorFor(
  PlayerSession session,
  ProfileRepository profiles,
) async {
  final user = session.user;
  if (user == null || user.isGuest) {
    throw const Auth(
      'Sign in with your account to share packs. Guests can still import '
      'them.',
    );
  }
  final profile = await profiles.getProfile(user.uid);
  if (profile == null) {
    throw const Auth('Choose a nickname before sharing packs.');
  }
  return PackAuthor(uid: user.uid, nickname: profile.nickname);
}

List<SingleChildWidget> dataProviders({
  required bool useFakes,
  required ProviderBindings bindings,
}) => <SingleChildWidget>[
  ...(useFakes ? _dataFakes() : _dataReal()),
  ...bindings.select(useFakes: useFakes),
];

/// C-16: the daily challenge. It needs [TriviaRepository] from the game
/// providers, so `buildAppProviders` adds it after them.
List<SingleChildWidget> dailyChallengeProviders({required bool useFakes}) =>
    <SingleChildWidget>[
      Provider<DailyChallengeRepository>(
        create: (context) {
          if (useFakes) {
            return FakeDailyChallengeRepository(
              trivia: context.read<TriviaRepository>(),
              matches: context.read<MatchRepository>(),
            );
          }
          final session = context.read<PlayerSession>();
          return DailyChallengeRepositoryImpl(
            firestore: FirebaseFirestore.instance,
            trivia: context.read<TriviaRepository>(),
            database: AppDatabase.instance,
            currentUid: () => session.user?.uid,
          );
        },
      ),
    ];
