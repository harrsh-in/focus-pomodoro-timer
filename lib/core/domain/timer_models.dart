import '../platform/sound_ids.dart';

enum SessionType {
  focus,
  shortBreak,
  longBreak;

  // Display name such as "Short break".
  String get label => switch (this) {
    focus => 'Focus',
    shortBreak => 'Short break',
    longBreak => 'Long break',
  };
}

enum TimerStatus { idle, running, paused, completed }

// How an interval left its slot. Focus time that ran counts in stats whatever the outcome.
enum SessionOutcome { completed, skipped, stopped }

class WorkTag {
  const WorkTag({
    required this.id,
    required this.name,
    required this.colorHex,
    this.isCustom = false,
    this.sortOrder = 0,
  });

  factory WorkTag.fromMap(Map<String, Object?> row) => WorkTag(
    id: row['id'] as String,
    name: row['name'] as String,
    colorHex: row['color_hex'] as int,
    isCustom: row['is_custom'] == 1,
    sortOrder: row['sort_order'] as int,
  );

  final String id;
  final String name;
  final int colorHex;
  final bool isCustom;
  final int sortOrder;

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'color_hex': colorHex,
    'is_custom': isCustom ? 1 : 0,
    'sort_order': sortOrder,
  };
}

class FocusSessionRecord {
  const FocusSessionRecord({
    required this.id,
    required this.tagId,
    required this.sessionType,
    required this.plannedDurationSec,
    required this.actualDurationSec,
    required this.completedAtMs,
    required this.localDayKey,
    required this.cycleStartMs,
    required this.roundNumber,
    required this.totalRounds,
    this.startedAtMs,
    this.outcome = SessionOutcome.completed,
  });

  final String id;
  final String? tagId;
  final SessionType sessionType;
  final int plannedDurationSec;
  final int actualDurationSec;
  final int completedAtMs;
  final String localDayKey; // Format: YYYY-MM-DD in device local timezone

  // First Start of the interval. Null for an interval skipped before it started.
  final int? startedAtMs;

  // Start of the cycle's first interval; groups the rows of one cycle.
  final int cycleStartMs;
  final int roundNumber;
  final int totalRounds;
  final SessionOutcome outcome;

  static String formatDayKey(DateTime localTime) {
    final year = localTime.year.toString().padLeft(4, '0');
    final month = localTime.month.toString().padLeft(2, '0');
    final day = localTime.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'tag_id': tagId,
    'session_type': sessionType.name,
    'planned_duration_sec': plannedDurationSec,
    'actual_duration_sec': actualDurationSec,
    'completed_at_ms': completedAtMs,
    'local_day_key': localDayKey,
    'started_at_ms': startedAtMs,
    'cycle_start_ms': cycleStartMs,
    'round_number': roundNumber,
    'total_rounds': totalRounds,
    'outcome': outcome.name,
  };
}

class TimerSettings {
  const TimerSettings({
    this.focusDuration = const Duration(minutes: 25),
    this.shortBreakDuration = const Duration(minutes: 5),
    this.longBreakDuration = const Duration(minutes: 15),
    this.roundsBeforeLongBreak = 4,
    this.autoStartBreaks = false,
    this.autoStartFocus = false,
    this.keepScreenAwake = true,
    this.hapticsEnabled = true,
    this.chimeId = 'soft_bell',
    this.dailyGoalMinutes,
    this.ambientId = noSoundId,
    this.ambientVolume = 50,
  });

  final Duration focusDuration;
  final Duration shortBreakDuration;
  final Duration longBreakDuration;
  final int roundsBeforeLongBreak;
  final bool autoStartBreaks;
  final bool autoStartFocus;
  final bool keepScreenAwake;
  final bool hapticsEnabled;
  final String chimeId;

  // Null until the user sets it; then the goal is one full cycle of focus.
  final int? dailyGoalMinutes;

  // Looping sound during focus: an id from AmbientService.sounds.
  final String ambientId;

  // Percent, 10 to 100.
  final int ambientVolume;

  static const minDailyGoalMinutes = 15;
  static const maxDailyGoalMinutes = 480;
  static const dailyGoalStepMinutes = 15;

  // Focus time wanted per day. Without a set goal it is one full cycle, kept inside the allowed range, so what Settings shows is what is used.
  Duration get dailyGoal => Duration(
    minutes:
        dailyGoalMinutes ??
        (focusDuration.inMinutes * roundsBeforeLongBreak).clamp(
          minDailyGoalMinutes,
          maxDailyGoalMinutes,
        ),
  );

  TimerSettings copyWith({
    Duration? focusDuration,
    Duration? shortBreakDuration,
    Duration? longBreakDuration,
    int? roundsBeforeLongBreak,
    bool? autoStartBreaks,
    bool? autoStartFocus,
    bool? keepScreenAwake,
    bool? hapticsEnabled,
    String? chimeId,
    int? dailyGoalMinutes,
    String? ambientId,
    int? ambientVolume,
  }) {
    return TimerSettings(
      focusDuration: focusDuration ?? this.focusDuration,
      shortBreakDuration: shortBreakDuration ?? this.shortBreakDuration,
      longBreakDuration: longBreakDuration ?? this.longBreakDuration,
      roundsBeforeLongBreak:
          roundsBeforeLongBreak ?? this.roundsBeforeLongBreak,
      autoStartBreaks: autoStartBreaks ?? this.autoStartBreaks,
      autoStartFocus: autoStartFocus ?? this.autoStartFocus,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      chimeId: chimeId ?? this.chimeId,
      dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
      ambientId: ambientId ?? this.ambientId,
      ambientVolume: ambientVolume ?? this.ambientVolume,
    );
  }

  Duration durationFor(SessionType type) {
    switch (type) {
      case SessionType.focus:
        return focusDuration;
      case SessionType.shortBreak:
        return shortBreakDuration;
      case SessionType.longBreak:
        return longBreakDuration;
    }
  }
}
