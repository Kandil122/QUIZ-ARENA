/// Daily play streak, counted in the player's local calendar. Owner: Member D.
///
/// This is not the in-game answer streak. [playedToday] is what the streak
/// warning (D-15.3) checks so it stays quiet after a game today.
class StreakState {
  const StreakState({
    this.dailyStreak = 0,
    this.bestDailyStreak = 0,
    this.lastPlayedDate,
  });

  final int dailyStreak;
  final int bestDailyStreak;

  /// Local calendar day, `yyyy-MM-dd`, or null when the player has not played.
  final String? lastPlayedDate;

  StreakState copyWith({
    int? dailyStreak,
    int? bestDailyStreak,
    String? lastPlayedDate,
  }) {
    return StreakState(
      dailyStreak: dailyStreak ?? this.dailyStreak,
      bestDailyStreak: bestDailyStreak ?? this.bestDailyStreak,
      lastPlayedDate: lastPlayedDate ?? this.lastPlayedDate,
    );
  }
}

/// `yyyy-MM-dd` of [local]'s calendar day. The clock time is ignored, so
/// 00:00 and 23:59 on the same date are the same day.
String calendarDay(DateTime local) {
  final year = local.year.toString().padLeft(4, '0');
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// True when [lastPlayedDate] is [localNow]'s calendar day.
bool playedToday(String? lastPlayedDate, DateTime localNow) =>
    lastPlayedDate != null && lastPlayedDate == calendarDay(localNow);

/// The streak after a finished game at [localNow].
///
/// Same day changes nothing. The next calendar day adds one. A gap of two
/// or more days starts again at 1.
StreakState nextStreak(StreakState current, DateTime localNow) {
  final today = calendarDay(localNow);
  if (current.lastPlayedDate == today) return current;

  final yesterday = calendarDay(_previousDay(localNow));
  final streak = current.lastPlayedDate == yesterday
      ? current.dailyStreak + 1
      : 1;
  return StreakState(
    dailyStreak: streak,
    bestDailyStreak: streak > current.bestDailyStreak
        ? streak
        : current.bestDailyStreak,
    lastPlayedDate: today,
  );
}

DateTime _previousDay(DateTime local) {
  final today = DateTime(local.year, local.month, local.day);
  final previous = today.subtract(const Duration(days: 1));
  return DateTime(previous.year, previous.month, previous.day);
}
