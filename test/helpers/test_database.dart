import 'package:pomodoro/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Fresh in-memory app database with the production schema and seed data.
Future<Database> openTestDatabase() {
  sqfliteFfiInit();
  return AppDatabase.open(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
  );
}

/// Inserts a `focus_sessions` row: a completed 25 minute focus in round 1 of
/// 4. [row] overrides any column; the cycle defaults to its own end time.
Future<void> insertSession(Database database, Map<String, Object?> row) =>
    database.insert('focus_sessions', {
      'session_type': 'focus',
      'planned_duration_sec': 1500,
      'actual_duration_sec': 1500,
      'completed_at_ms': 0,
      'local_day_key': '2026-12-13',
      'round_number': 1,
      'total_rounds': 4,
      'outcome': 'completed',
      'cycle_start_ms': row['completed_at_ms'] ?? 0,
      ...row,
    });
