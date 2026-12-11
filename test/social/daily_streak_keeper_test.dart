import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/data/streak/daily_streak_keeper.dart';
import 'package:quiz_arena/domain/streak_rules.dart';

void main() {
  late FakeProfileRepository profiles;
  late DailyStreakKeeper keeper;

  setUp(() async {
    profiles = FakeProfileRepository();
    await profiles.createProfile(uid: 'u1', nickname: 'QuizMaster');
    keeper = DailyStreakKeeper(profiles: profiles);
  });

  tearDown(() => profiles.dispose());

  test('two games on the same day do not double the streak', () async {
    final morning = DateTime(2026, 12, 7, 8);
    final evening = DateTime(2026, 12, 7, 21);

    await keeper.recordFinishedGame(
      uid: 'u1',
      isGuest: false,
      localNow: morning,
      online: true,
    );
    final again = await keeper.recordFinishedGame(
      uid: 'u1',
      isGuest: false,
      localNow: evening,
      online: true,
    );

    expect(again.dailyStreak, 1);
    expect((await profiles.getProfile('u1'))?.dailyStreak, 1);
    expect(playedToday(again.lastPlayedDate, evening), isTrue);
  });

  test('an offline game is stored and synced later', () async {
    await keeper.recordFinishedGame(
      uid: 'u1',
      isGuest: false,
      localNow: DateTime(2026, 12, 7, 18),
      online: false,
    );

    expect(keeper.local.dailyStreak, 1);
    expect(keeper.needsSync, isTrue);
    expect((await profiles.getProfile('u1'))?.dailyStreak, 0);

    await keeper.sync('u1');

    expect(keeper.needsSync, isFalse);
    expect((await profiles.getProfile('u1'))?.dailyStreak, 1);
    expect((await profiles.getProfile('u1'))?.lastPlayedDate, '2026-12-07');
  });

  test('a guest streak stays on the phone', () async {
    final streak = await keeper.recordFinishedGame(
      uid: null,
      isGuest: true,
      localNow: DateTime(2026, 12, 7),
      online: true,
    );

    expect(streak.dailyStreak, 1);
    expect(keeper.needsSync, isFalse);
    expect((await profiles.getProfile('u1'))?.dailyStreak, 0);
  });

  test('the warning is skipped once today is already played', () async {
    await keeper.recordFinishedGame(
      uid: 'u1',
      isGuest: false,
      localNow: DateTime(2026, 12, 7, 12),
      online: true,
    );

    expect(
      playedToday(keeper.local.lastPlayedDate, DateTime(2026, 12, 7, 20)),
      isTrue,
    );
    expect(
      playedToday(keeper.local.lastPlayedDate, DateTime(2026, 12, 8, 0)),
      isFalse,
    );
  });
}
