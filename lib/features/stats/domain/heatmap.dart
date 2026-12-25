// How far back the heatmap reaches, in week columns.
enum HeatmapRange {
  weeks12(12),
  year(53);

  const HeatmapRange(this.weeks);

  final int weeks;
}

// Monday of the week that contains [day], at local midnight.
DateTime mondayOf(DateTime day) =>
    DateTime(day.year, day.month, day.day - (day.weekday - 1));

// Mondays of the last [count] weeks, oldest first, ending with the week that contains [today].
List<DateTime> heatmapWeeks(DateTime today, int count) {
  final last = mondayOf(today);
  return [
    for (var index = count - 1; index >= 0; index--)
      DateTime(last.year, last.month, last.day - 7 * index),
  ];
}

// 0 = no focus, 1 = under half the goal, 2 = at least half, 3 = goal met. Without a goal any focus counts as met.
int heatLevel(int focusSec, int goalSec) {
  if (focusSec <= 0) return 0;
  if (focusSec >= goalSec) return 3;
  return focusSec * 2 >= goalSec ? 2 : 1;
}

// Longest run of consecutive days in [dayKeys] (`YYYY-MM-DD`).
int longestStreak(Iterable<String> dayKeys) {
  final days = dayKeys.map(DateTime.parse).toList()..sort();
  var best = 0;
  var run = 0;
  DateTime? previous;
  for (final day in days) {
    final continues =
        previous != null &&
        DateTime(previous.year, previous.month, previous.day + 1) == day;
    run = continues ? run + 1 : 1;
    if (run > best) best = run;
    previous = day;
  }
  return best;
}
