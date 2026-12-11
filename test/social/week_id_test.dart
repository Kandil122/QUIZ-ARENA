import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/features/leaderboard_profile/week_id.dart';

void main() {
  test('mid-year dates use the current year and a padded week', () {
    expect(isoWeekId(DateTime(2026, 12, 8)), '2026-W50');
    expect(isoWeekId(DateTime(2026, 3, 2)), '2026-W10');
    expect(isoWeekId(DateTime(2026, 1, 5)), '2026-W02');
  });

  test('weeks run Monday to Sunday', () {
    expect(isoWeekId(DateTime(2026, 12, 7)), '2026-W50'); // Monday
    expect(isoWeekId(DateTime(2026, 12, 13, 23, 59)), '2026-W50'); // Sunday
    expect(isoWeekId(DateTime(2026, 12, 14)), '2026-W51'); // Monday
  });

  test('early January can belong to the previous year', () {
    expect(isoWeekId(DateTime(2021, 1, 1)), '2020-W53');
    expect(isoWeekId(DateTime(2027, 1, 1)), '2026-W53');
    expect(isoWeek(DateTime(2023, 1, 1)), (year: 2022, week: 52));
  });

  test('the year boundary keeps its ISO week through midnight', () {
    expect(isoWeekId(DateTime(2020, 12, 31, 23, 59)), '2020-W53');
    expect(isoWeekId(DateTime(2021, 1, 1)), '2020-W53');
    expect(isoWeekId(DateTime(2021, 1, 4)), '2021-W01');
  });

  test('late December can belong to the next year', () {
    expect(isoWeekId(DateTime(2024, 12, 30)), '2025-W01');
    expect(isoWeekId(DateTime(2025, 12, 29)), '2026-W01');
  });
}
