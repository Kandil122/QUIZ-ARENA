import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/domain/streak_rules.dart';

void main() {
  const none = StreakState();

  test('the same day does not add another day', () {
    final monday = DateTime(2026, 12, 7, 9);
    final later = DateTime(2026, 12, 7, 23, 59);
    final once = nextStreak(none, monday);
    final twice = nextStreak(once, later);

    expect(once.dailyStreak, 1);
    expect(twice.dailyStreak, 1);
    expect(twice.bestDailyStreak, 1);
    expect(playedToday(twice.lastPlayedDate, later), isTrue);
  });

  test('the next day continues, a gap starts over', () {
    final monday = nextStreak(none, DateTime(2026, 12, 7));
    final tuesday = nextStreak(monday, DateTime(2026, 12, 8));
    final thursday = nextStreak(tuesday, DateTime(2026, 12, 10));

    expect(tuesday.dailyStreak, 2);
    expect(thursday.dailyStreak, 1);
    expect(thursday.bestDailyStreak, 2);
    expect(
      playedToday(thursday.lastPlayedDate, DateTime(2026, 12, 9)),
      isFalse,
    );
  });

  test('month and year boundaries and local midnight', () {
    final endOfJan = nextStreak(none, DateTime(2026, 1, 31, 23, 59));
    final febFirst = nextStreak(endOfJan, DateTime(2026, 2, 1, 0));
    expect(febFirst.dailyStreak, 2);
    expect(febFirst.lastPlayedDate, '2026-02-01');

    final gap = nextStreak(endOfJan, DateTime(2026, 2, 2, 0));
    expect(gap.dailyStreak, 1);

    final newYearEve = nextStreak(none, DateTime(2025, 12, 31, 23, 59));
    final newYear = nextStreak(newYearEve, DateTime(2026, 1, 1, 0));
    expect(newYear.dailyStreak, 2);
    expect(newYear.lastPlayedDate, '2026-01-01');
    expect(
      playedToday(newYear.lastPlayedDate, DateTime(2026, 1, 1, 0)),
      isTrue,
    );
  });
}
