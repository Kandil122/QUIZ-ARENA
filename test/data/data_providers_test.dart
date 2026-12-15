import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/di/data_providers.dart';
import 'package:quiz_arena/app/di/game_providers.dart';
import 'package:quiz_arena/app/di/provider_bindings.dart';
import 'package:quiz_arena/app/session/player_session.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/data/sync/pending_score_queue_impl.dart';
import 'package:quiz_arena/data/sync/sync_service.dart';
import 'package:quiz_arena/domain/models/auth_user.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:quiz_arena/domain/repositories/pack_repository.dart';
import 'package:quiz_arena/domain/repositories/pending_score_queue.dart';
import 'package:quiz_arena/domain/repositories/question_cache_dao.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';

void main() {
  testWidgets('fake data providers expose the 4 local data contracts', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MultiProvider(
        providers: dataProviders(
          useFakes: true,
          bindings: const ProviderBindings.empty(),
        ),
        child: Builder(
          builder: (ctx) {
            context = ctx;
            return const SizedBox();
          },
        ),
      ),
    );

    final matches = context.read<MatchRepository>();
    final queue = context.read<PendingScoreQueue>();
    expect(context.read<QuestionCacheDao>(), isNotNull);
    expect(context.read<PackRepository>(), isNotNull);

    expect(await matches.getHistory(fakeLocalPlayerId), hasLength(4));
    expect(await queue.pending(), hasLength(1));

    await tester.pumpWidget(const SizedBox());
  });

  test('real mode exposes SQLite-backed data and sync providers', () {
    final providers = dataProviders(
      useFakes: false,
      bindings: const ProviderBindings.empty(),
    );

    expect(providers.whereType<Provider<QuestionCacheDao>>(), hasLength(1));
    expect(
      providers.whereType<Provider<PendingScoreQueueImpl>>(),
      hasLength(1),
    );
    expect(
      providers
          .whereType<ProxyProvider<PendingScoreQueueImpl, PendingScoreQueue>>(),
      hasLength(1),
    );
    expect(providers.whereType<Provider<SyncService>>(), hasLength(1));
    expect(
      providers
          .whereType<
            ProxyProvider2<PendingScoreQueueImpl, SyncService, MatchRepository>
          >(),
      hasLength(1),
    );
    expect(providers.whereType<Provider<PackRepository>>(), hasLength(1));
  });

  test('game providers have fake and real trivia bindings', () {
    final fakes = gameProviders(
      useFakes: true,
      bindings: const ProviderBindings.empty(),
    );
    final real = gameProviders(
      useFakes: false,
      bindings: const ProviderBindings.empty(),
    );

    expect(fakes.whereType<Provider<TriviaRepository>>(), hasLength(1));
    expect(real.whereType<Provider<TriviaRepository>>(), hasLength(1));
  });

  group('packAuthorFor (C-13)', () {
    Future<PlayerSession> sessionFor(AuthUser? user) async {
      final auth = FakeAuthRepository(signedInAs: user);
      addTearDown(auth.dispose);
      final session = PlayerSession(auth);
      addTearDown(session.dispose);
      return session;
    }

    test('a registered player shares under their nickname', () async {
      final profiles = FakeProfileRepository();
      await profiles.createProfile(uid: 'u1', nickname: 'Quizzer');
      final session = await sessionFor(
        const AuthUser(uid: 'u1', isGuest: false, email: 'a@b.c'),
      );

      final author = await packAuthorFor(session, profiles);

      expect(author.uid, 'u1');
      expect(author.nickname, 'Quizzer');
    });

    test('guests and signed-out players cannot share', () async {
      final profiles = FakeProfileRepository();
      final guest = await sessionFor(const AuthUser(uid: 'g', isGuest: true));
      final signedOut = await sessionFor(null);

      await expectLater(packAuthorFor(guest, profiles), throwsA(isA<Auth>()));
      await expectLater(
        packAuthorFor(signedOut, profiles),
        throwsA(isA<Auth>()),
      );
    });

    test('a player without a profile is asked for a nickname', () async {
      final session = await sessionFor(
        const AuthUser(uid: 'u2', isGuest: false, email: 'a@b.c'),
      );

      await expectLater(
        packAuthorFor(session, FakeProfileRepository()),
        throwsA(isA<Auth>()),
      );
    });
  });
}
