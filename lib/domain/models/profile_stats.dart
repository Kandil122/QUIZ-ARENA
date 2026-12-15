/// Profile statistics read from the local match history. Owner: Member C
/// (C-14, #46). Used by: D (Profile charts, D-16).
///
/// Accuracy per category is `CategoryAccuracy` in `match.dart`.
library;

/// How many games the player finished in one calendar week.
class WeeklyGames {
  const WeeklyGames({required this.weekStart, required this.games});

  /// Monday 00:00 local time, the first moment of the week.
  final DateTime weekStart;

  /// Matches the player owns (`matches.player_id`) that finished in
  /// `[weekStart, next Monday)`. Every mode counts.
  final int games;

  /// The first day of the week that holds [now]: Monday 00:00 local time.
  static DateTime startOfWeek(DateTime now) {
    final local = now.toLocal();
    return DateTime(local.year, local.month, local.day - (local.weekday - 1));
  }

  /// The [weeks] + 1 boundaries of the last [weeks] weeks, oldest first,
  /// ending with next Monday. Week `i` is `[result[i], result[i + 1])`.
  ///
  /// Built with calendar days, not 7 × 24 hours, so a week that holds a
  /// daylight saving change still starts at local midnight.
  static List<DateTime> boundaries(DateTime now, int weeks) {
    RangeError.checkValueInInterval(weeks, 1, maxWeeks, 'weeks');
    final current = startOfWeek(now);
    return <DateTime>[
      for (var i = weeks - 1; i >= -1; i--)
        DateTime(current.year, current.month, current.day - 7 * i),
    ];
  }

  /// Most weeks one query may ask for.
  static const int maxWeeks = 104;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WeeklyGames &&
          other.weekStart == weekStart &&
          other.games == games;

  @override
  int get hashCode => Object.hash(weekStart, games);

  @override
  String toString() =>
      'WeeklyGames(${weekStart.toIso8601String().substring(0, 10)}, $games)';
}

/// How long the player takes to answer, over all their matches.
class AnswerTimeStats {
  const AnswerTimeStats({required this.answered, required this.averageMs});

  /// Nothing answered yet.
  static const AnswerTimeStats empty = AnswerTimeStats(
    answered: 0,
    averageMs: 0,
  );

  /// Answers counted: every answer except skipped ones. A timeout counts,
  /// with the full time it took.
  final int answered;

  /// Mean `time_taken_ms` of those answers, or 0 when [answered] is 0.
  final double averageMs;

  /// [averageMs] as a [Duration], rounded to the millisecond.
  Duration get average => Duration(milliseconds: averageMs.round());

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnswerTimeStats &&
          other.answered == answered &&
          other.averageMs == averageMs;

  @override
  int get hashCode => Object.hash(answered, averageMs);

  @override
  String toString() =>
      'AnswerTimeStats(${averageMs.toStringAsFixed(0)} ms over $answered)';
}
