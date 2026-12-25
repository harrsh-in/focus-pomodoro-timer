import 'package:sqflite/sqflite.dart';

import '../../../core/domain/timer_models.dart';
import '../domain/pomodoro_state_machine.dart';

class TimerSnapshotRepository {
  const TimerSnapshotRepository(this._database);

  final Database _database;

  // The saved state, or null when there is none or it cannot be read (an unknown status or type); the app then starts from a fresh state instead of failing at launch.
  Future<TimerState?> load() async {
    final rows = await _database.query('timer_snapshot', where: 'id = 1');
    if (rows.isEmpty) return null;
    final row = rows.first;
    try {
      return TimerState(
        status: TimerStatus.values.byName(row['status'] as String),
        sessionType: SessionType.values.byName(row['session_type'] as String),
        activeTagId: row['active_tag_id'] as String?,
        currentRound: row['current_round'] as int,
        totalRounds: row['total_rounds'] as int,
        plannedDurationMs: row['planned_duration_ms'] as int,
        remainingMsWhenPaused: row['remaining_ms_when_paused'] as int,
        targetEndEpochMs: row['target_end_epoch_ms'] as int?,
        intervalStartMs: row['interval_start_ms'] as int?,
        cycleStartMs: row['cycle_start_ms'] as int?,
      );
    } on ArgumentError {
      return null;
    }
  }

  // Saves [state]. A [completedSession] is inserted in the same transaction so a crash can never leave a recorded session with a stale running snapshot, which would record it twice on the next launch. If its tag was deleted meanwhile, the session is saved without a tag: a missing tag must never block the save.
  Future<void> save(TimerState state, {FocusSessionRecord? completedSession}) {
    return _database.transaction((transaction) async {
      if (completedSession != null) {
        final row = completedSession.toMap();
        final tagId = completedSession.tagId;
        if (tagId != null &&
            (await transaction.query(
              'tags',
              where: 'id = ?',
              whereArgs: [tagId],
            )).isEmpty) {
          row['tag_id'] = null;
        }
        await transaction.insert('focus_sessions', row);
      }
      await transaction.insert('timer_snapshot', {
        'id': 1,
        'status': state.status.name,
        'session_type': state.sessionType.name,
        'active_tag_id': state.activeTagId,
        'current_round': state.currentRound,
        'total_rounds': state.totalRounds,
        'planned_duration_ms': state.plannedDurationMs,
        'remaining_ms_when_paused': state.remainingMsWhenPaused,
        'target_end_epoch_ms': state.targetEndEpochMs,
        'interval_start_ms': state.intervalStartMs,
        'cycle_start_ms': state.cycleStartMs,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }
}
