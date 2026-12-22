import 'package:sqflite/sqflite.dart';

import '../domain/pomodoro_state_machine.dart';
import '../domain/timer_models.dart';

class TimerSnapshotRepository {
  final Database _db;

  const TimerSnapshotRepository(this._db);

  Future<TimerState?> load() async {
    final rows = await _db.query('timer_snapshot', where: 'id = 1');
    if (rows.isEmpty) return null;
    final row = rows.first;
    return TimerState(
      status: TimerStatus.values.byName(row['status']! as String),
      sessionType: SessionType.values.byName(row['session_type']! as String),
      activeTagId: row['active_tag_id'] as String?,
      currentRound: row['current_round']! as int,
      totalRounds: row['total_rounds']! as int,
      plannedDurationMs: row['planned_duration_ms']! as int,
      remainingMsWhenPaused: row['remaining_ms_when_paused']! as int,
      targetEndEpochMs: row['target_end_epoch_ms'] as int?,
      intervalStartMs: row['interval_start_ms'] as int?,
      cycleStartMs: row['cycle_start_ms'] as int?,
    );
  }

  /// Saves [state]. A [completedSession] is inserted in the same transaction
  /// so a crash can never leave a recorded session with a stale running
  /// snapshot, which would record it twice on the next launch.
  Future<void> save(TimerState state, {FocusSessionRecord? completedSession}) {
    return _db.transaction((txn) async {
      if (completedSession != null) {
        await txn.insert('focus_sessions', completedSession.toMap());
      }
      await txn.insert('timer_snapshot', {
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
