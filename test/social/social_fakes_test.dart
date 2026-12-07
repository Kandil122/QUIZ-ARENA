import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/data/repositories/fake_challenge_repository.dart';
import 'package:quiz_arena/data/repositories/fake_leaderboard_repository.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/data/repositories/fake_shared_pack_remote.dart';
import 'package:quiz_arena/domain/models/challenge.dart';
import 'package:quiz_arena/domain/models/game_result.dart';
import 'package:quiz_arena/domain/models/question_copy.dart';
import 'package:quiz_arena/domain/models/score_submission.dart';
import 'package:quiz_arena/domain/models/shared_pack.dart';

void main() {
  group('FakeAuthRepository', () {
    late FakeAuthRepository auth;
    setUp(() => auth = FakeAuthRepository());
    tearDown(() => auth.dispose());

    test('register signs in, sign-out signs out', () async {
      final user = await auth.register(email: 'a@b.com', password: 'secret1');

      expect(auth.currentUser, user);
      expect(user.isGuest, isFalse);

      await auth.signOut();
      expect(auth.currentUser, isNull);
    });

    test('sign-in needs the right password, email ignores case', () async {
      await auth.register(email: 'Adham@Mail.com', password: 'secret1');
      await auth.signOut();

      expect(
        () => auth.signInWithEmail(email: 'adham@mail.com', password: 'nope'),
        throwsA(isA<Auth>()),
      );
      final user = await auth.signInWithEmail(
        email: 'adham@mail.com',
        password: 'secret1',
      );
      expect(user.isGuest, isFalse);
    });

    test('the same email cannot register twice', () async {
      await auth.register(email: 'a@b.com', password: 'secret1');
      expect(
        () => auth.register(email: 'A@B.com', password: 'secret2'),
        throwsA(isA<Validation>()),
      );
    });

    test('guest sign-in gives a guest user', () async {
      final guest = await auth.signInAsGuest();
      expect(guest.isGuest, isTrue);
      expect(guest.email, isNull);
    });

    test(
      'authStateChanges sends the current user first, then changes',
      () async {
        final states = <bool>[];
        final sub = auth.authStateChanges().listen(
          (u) => states.add(u != null),
        );
        await pumpEventQueue();

        await auth.signInAsGuest();
        await auth.signOut();
        await pumpEventQueue();

        expect(states, [false, true, false]);
        await sub.cancel();
      },
    );

    test('password reset records the address', () async {
      await auth.sendPasswordReset(' a@b.com ');
      expect(auth.sentPasswordResets, ['a@b.com']);
    });
  });

  group('FakeProfileRepository', () {
    late FakeProfileRepository profiles;
    setUp(() => profiles = FakeProfileRepository());
    tearDown(() => profiles.dispose());

    test('a nickname is unique, ignoring case', () async {
      await profiles.createProfile(uid: 'u1', nickname: 'NileNinja');

      expect(await profiles.isNicknameAvailable('nileninja'), isFalse);
      expect(await profiles.isNicknameAvailable('Other'), isTrue);
      expect(
        () => profiles.createProfile(uid: 'u2', nickname: 'NILENINJA'),
        throwsA(isA<Conflict>()),
      );
      expect(await profiles.findUidByNickname('NileNINJA'), 'u1');
    });

    test('daily streak: same day, next day, then a gap', () async {
      await profiles.createProfile(uid: 'u1', nickname: 'Nile');

      await profiles.recordPlayedToday('u1', DateTime(2026, 12, 31));
      await profiles.recordPlayedToday('u1', DateTime(2026, 12, 31, 23));
      expect((await profiles.getProfile('u1'))!.dailyStreak, 1);

      // Across a year boundary.
      await profiles.recordPlayedToday('u1', DateTime(2027, 1, 1));
      var p = await profiles.getProfile('u1');
      expect(p!.dailyStreak, 2);
      expect(p.lastPlayedDate, '2027-01-01');

      await profiles.recordPlayedToday('u1', DateTime(2027, 1, 5));
      p = await profiles.getProfile('u1');
      expect(p!.dailyStreak, 1);
      expect(p.bestDailyStreak, 2);
    });

    test('sample data has profiles to show', () async {
      final sample = FakeProfileRepository.withSampleData();
      expect(sample.all, isNotEmpty);
      await sample.dispose();
    });
  });

  group('FakeLeaderboardRepository', () {
    late FakeLeaderboardRepository board;
    setUp(() async {
      board = FakeLeaderboardRepository();
      await board.profiles.createProfile(uid: 'u1', nickname: 'Nile');
      await board.profiles.createProfile(uid: 'u2', nickname: 'Pharaoh');
    });
    tearDown(() => board.dispose());

    ScoreSubmission score(
      String scoreId, {
      String uid = 'u1',
      int points = 500,
      String weekId = '2026-W50',
    }) => ScoreSubmission(
      scoreId: scoreId,
      uid: uid,
      nickname: uid,
      matchId: 'm-$scoreId',
      mode: ScoreMode.solo,
      points: points,
      correct: 6,
      total: 10,
      weekId: weekId,
      playedAt: DateTime(2026, 12, 7),
    );

    test('the same scoreId submitted twice is counted once', () async {
      await board.submitScore(score('s1'));
      await board.submitScore(score('s1'));

      expect(board.countedScores, 1);
      final p = await board.profiles.getProfile('u1');
      expect(p!.totalPoints, 500);
      expect(p.gamesPlayed, 1);
    });

    test('a lower weekly score does not replace a higher one', () async {
      await board.submitScore(score('s1', points: 900));
      await board.submitScore(score('s2', points: 300));

      final weekly = await board.watchWeekly('2026-W50').first;
      expect(weekly.single.points, 900);

      // Both games still add to the global total.
      final global = await board.watchGlobal().first;
      expect(global.first.points, 1200);
    });

    test('weeks are kept apart', () async {
      await board.submitScore(score('s1', weekId: '2026-W50'));
      expect(await board.watchWeekly('2026-W51').first, isEmpty);
    });

    test('the global list updates live', () async {
      final tops = <String>[];
      final sub = board.watchGlobal().listen(
        (list) => tops.add(list.isEmpty ? '-' : list.first.uid),
      );
      await pumpEventQueue();

      await board.submitScore(score('s1', uid: 'u2', points: 700));
      await pumpEventQueue();

      expect(tops.last, 'u2');
      await sub.cancel();
    });

    test('sample data fills both tabs', () async {
      final sample = FakeLeaderboardRepository.withSampleData();
      expect(await sample.watchGlobal().first, isNotEmpty);
      expect(await sample.watchWeekly('2026-W50').first, isNotEmpty);
      await sample.dispose();
    });
  });

  group('FakeChallengeRepository', () {
    late FakeChallengeRepository challenges;
    setUp(() => challenges = FakeChallengeRepository());
    tearDown(() => challenges.dispose());

    GameResult result(String uid, int points) => GameResult(
      uid: uid,
      nickname: uid,
      points: points,
      correct: 7,
      total: 10,
      timeTakenMs: 51000,
      completedAt: DateTime(2026, 12, 7),
    );

    Challenge challenge(String id, {int minute = 0}) => Challenge(
      challengeId: id,
      fromUid: 'a',
      fromNickname: 'a',
      toUid: 'b',
      toNickname: 'b',
      questions: const [
        QuestionCopy(
          id: 'q1',
          text: 'Longest river?',
          options: ['Nile', 'Amazon', 'Yangtze', 'Danube'],
          correctIndex: 0,
        ),
      ],
      fromResult: result('a', 800),
      createdAt: DateTime(2026, 12, 7, 10, minute),
    );

    test('stores the exact question set', () async {
      await challenges.createChallenge(challenge('c1'));
      final stored = await challenges.getChallenge('c1');
      expect(stored!.questions, challenge('c1').questions);
    });

    test('incoming and sent lists are newest first', () async {
      await challenges.createChallenge(challenge('old'));
      await challenges.createChallenge(challenge('new', minute: 5));

      final incoming = await challenges.watchIncoming('b').first;
      final sent = await challenges.watchSent('a').first;
      expect(incoming.map((c) => c.challengeId), ['new', 'old']);
      expect(sent.map((c) => c.challengeId), ['new', 'old']);
      expect(await challenges.watchIncoming('a').first, isEmpty);
    });

    test('only the first attempt counts; a retry is fine', () async {
      await challenges.createChallenge(challenge('c1'));

      await challenges.submitAttempt(
        challengeId: 'c1',
        attemptId: 'att-1',
        result: result('b', 900),
      );
      // Retry of the same upload.
      await challenges.submitAttempt(
        challengeId: 'c1',
        attemptId: 'att-1',
        result: result('b', 900),
      );
      // A second, different attempt.
      expect(
        () => challenges.submitAttempt(
          challengeId: 'c1',
          attemptId: 'att-2',
          result: result('b', 1000),
        ),
        throwsA(isA<Conflict>()),
      );

      final done = await challenges.getChallenge('c1');
      expect(done!.isCompleted, isTrue);
      expect(done.toResult!.points, 900);
    });

    test('an unknown challenge cannot be attempted', () {
      expect(
        () => challenges.submitAttempt(
          challengeId: 'missing',
          attemptId: 'x',
          result: result('b', 1),
        ),
        throwsA(isA<NoResults>()),
      );
    });
  });

  group('FakeSharedPackRemote', () {
    final remote = FakeSharedPackRemote(random: Random(431));
    const questions = [
      QuestionCopy(
        id: 'p1',
        text: 'Who built the Great Pyramid?',
        options: ['Khufu', 'Ramses II', 'Tutankhamun', 'Cleopatra'],
        correctIndex: 0,
      ),
    ];

    test('upload gives a 6-character code from the allowed alphabet', () async {
      final pack = await remote.uploadPack(
        title: 'Egypt',
        description: 'Ancient history',
        authorUid: 'u1',
        authorNickname: 'Nile',
        questions: questions,
      );

      expect(pack.shareCode, hasLength(SharedPack.shareCodeLength));
      for (final ch in pack.shareCode.split('')) {
        expect(SharedPack.shareCodeAlphabet, contains(ch));
      }
    });

    test('download returns the same pack, code ignores case', () async {
      final up = await remote.uploadPack(
        title: 'Egypt',
        description: '',
        authorUid: 'u1',
        authorNickname: 'Nile',
        questions: questions,
      );

      final down = await remote.downloadPack(up.shareCode.toLowerCase());
      expect(down.title, 'Egypt');
      expect(down.questions, questions);
    });

    test('an unknown code fails', () {
      expect(() => remote.downloadPack('ZZZZZZ'), throwsA(isA<NoResults>()));
    });
  });
}
