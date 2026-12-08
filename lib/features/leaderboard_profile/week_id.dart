/// ISO 8601 week id for the weekly leaderboard, for example `2026-W50`.
///
/// Weeks start on Monday, and week 1 is the week with the year's first
/// Thursday, so the first days of January can belong to the previous
/// year's last week. Matches the `weekly/{weekId}` document ids.
String isoWeekId(DateTime date) {
  final (:year, :week) = isoWeek(date);
  return '$year-W${week.toString().padLeft(2, '0')}';
}

/// The ISO week-numbering year and week number (1–53) of [date]'s
/// calendar day.
({int year, int week}) isoWeek(DateTime date) {
  final day = DateTime.utc(date.year, date.month, date.day);
  final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
  final firstOfYear = DateTime.utc(thursday.year);
  final week = thursday.difference(firstOfYear).inDays ~/ 7 + 1;
  return (year: thursday.year, week: week);
}
