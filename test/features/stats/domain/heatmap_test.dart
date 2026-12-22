import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/stats/domain/heatmap.dart';

void main() {
  test('heat level changes exactly at half the goal and at the goal', () {
    const goal = 6000; // 100 minutes
    expect(heatLevel(0, goal), 0);
    expect(heatLevel(1, goal), 1);
    expect(heatLevel(2999, goal), 1);
    expect(heatLevel(3000, goal), 2);
    expect(heatLevel(5999, goal), 2);
    expect(heatLevel(6000, goal), 3);
    expect(heatLevel(9000, goal), 3);
  });

  test('weeks start on Monday and end with the current week', () {
    final sunday = DateTime(2026, 12, 13);
    expect(mondayOf(sunday), DateTime(2026, 12, 7));
    expect(mondayOf(DateTime(2026, 12, 7)), DateTime(2026, 12, 7));
    final weeks = heatmapWeeks(sunday, 12);
    expect(weeks, hasLength(12));
    expect(weeks.last, DateTime(2026, 12, 7));
    expect(weeks.first, DateTime(2026, 9, 21));
  });

  test('longest streak counts consecutive days across a month end', () {
    expect(longestStreak([]), 0);
    expect(
      longestStreak(['2026-11-29', '2026-11-30', '2026-12-01', '2026-12-05']),
      3,
    );
    expect(longestStreak(['2026-12-05', '2026-12-01']), 1);
  });
}
