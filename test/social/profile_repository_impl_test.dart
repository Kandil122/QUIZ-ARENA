import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/remote/firebase/firestore_paths.dart';
import 'package:quiz_arena/data/repositories/profile_repository_impl.dart';
import 'package:quiz_arena/domain/models/player_profile.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late ProfileRepositoryImpl repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = ProfileRepositoryImpl(firestore);
  });

  Future<Map<String, dynamic>> doc(String path) async {
    final snap = await firestore.doc(path).get();
    return snap.data() ?? const <String, dynamic>{};
  }

  test('an available nickname can be reserved, keeping its spelling', () async {
    expect(await repository.isNicknameAvailable('QuizMaster'), isTrue);

    final profile = await repository.createProfile(
      uid: 'u1',
      nickname: '  QuizMaster ',
    );

    expect(
      profile,
      isA<PlayerProfile>()
          .having((p) => p.uid, 'uid', 'u1')
          .having((p) => p.nickname, 'nickname', 'QuizMaster')
          .having((p) => p.totalPoints, 'totalPoints', 0)
          .having((p) => p.gamesPlayed, 'gamesPlayed', 0),
    );
    final storedProfile = await repository.getProfile('u1');
    expect(storedProfile?.uid, profile.uid);
    expect(storedProfile?.nickname, profile.nickname);
    expect(await repository.isNicknameAvailable('quizmaster'), isFalse);
    expect(await repository.findUidByNickname('QUIZMASTER'), 'u1');

    final reserved = await doc(FirestorePaths.nickname('QuizMaster'));
    final stored = await doc(FirestorePaths.profile('u1'));
    expect(reserved['uid'], 'u1');
    expect(reserved['nickname'], 'QuizMaster');
    expect(reserved['createdAt'], isA<Timestamp>());
    expect(stored['nicknameLower'], 'quizmaster');
    expect(stored['createdAt'], isA<Timestamp>());
  });

  test('the same nickname with different spelling is taken', () async {
    await repository.createProfile(uid: 'u1', nickname: 'QuizMaster');

    await expectLater(
      repository.createProfile(uid: 'u2', nickname: 'quizmaster'),
      throwsA(isA<Conflict>()),
    );

    expect(await repository.getProfile('u2'), isNull);
    expect(await repository.findUidByNickname('quizmaster'), 'u1');
  });

  test('a nickname that is too short or too long is rejected', () async {
    await expectLater(
      repository.createProfile(uid: 'u1', nickname: 'ab'),
      throwsA(
        isA<Validation>().having(
          (error) => error.message,
          'message',
          contains('3 to 15'),
        ),
      ),
    );
    await expectLater(
      repository.createProfile(uid: 'u1', nickname: 'a' * 16),
      throwsA(
        isA<Validation>().having(
          (error) => error.message,
          'message',
          contains('3 to 15'),
        ),
      ),
    );

    expect(await repository.getProfile('u1'), isNull);
  });

  test(
    'a profile is emitted as soon as it exists, then on each change',
    () async {
      final seen = <PlayerProfile?>[];
      final subscription = repository.watchProfile('u1').listen(seen.add);
      await pumpEventQueue();
      expect(seen, <PlayerProfile?>[null]);

      await repository.createProfile(uid: 'u1', nickname: 'QuizMaster');
      await pumpEventQueue();

      expect(seen.last?.nickname, 'QuizMaster');
      await subscription.cancel();
    },
  );

  test('playing today starts, continues or keeps the streak', () async {
    await repository.createProfile(uid: 'u1', nickname: 'QuizMaster');
    final monday = DateTime(2026, 12, 7);
    final tuesday = DateTime(2026, 12, 8);
    final thursday = DateTime(2026, 12, 10);

    await repository.recordPlayedToday('u1', monday);
    await repository.recordPlayedToday('u1', monday);
    expect((await repository.getProfile('u1'))?.dailyStreak, 1);

    await repository.recordPlayedToday('u1', tuesday);
    expect((await repository.getProfile('u1'))?.dailyStreak, 2);
    expect((await repository.getProfile('u1'))?.bestDailyStreak, 2);

    await repository.recordPlayedToday('u1', thursday);
    final profile = await repository.getProfile('u1');
    expect(profile?.dailyStreak, 1);
    expect(profile?.bestDailyStreak, 2);
    expect(profile?.lastPlayedDate, '2026-12-10');
  });
}
