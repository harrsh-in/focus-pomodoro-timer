import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'seed_data.dart';

abstract final class AppDatabase {
  static const _fileName = 'pomodoro.db';
  static const _version = 2;

  /// Opens the app database. Tests pass an FFI [factory] and an in-memory
  /// [path].
  static Future<Database> open({DatabaseFactory? factory, String? path}) async {
    final dbFactory = factory ?? databaseFactory;
    final dbPath =
        path ?? p.join(await dbFactory.getDatabasesPath(), _fileName);
    return dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: _version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  // sqflite runs onCreate inside a transaction.
  static Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch()
      ..execute('''
        CREATE TABLE tags (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL UNIQUE,
          color_hex INTEGER NOT NULL,
          is_custom INTEGER NOT NULL DEFAULT 0,
          sort_order INTEGER NOT NULL DEFAULT 0,
          created_at_ms INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE focus_sessions (
          id TEXT PRIMARY KEY,
          tag_id TEXT,
          session_type TEXT NOT NULL
            CHECK (session_type IN ('focus', 'shortBreak', 'longBreak')),
          planned_duration_sec INTEGER NOT NULL,
          actual_duration_sec INTEGER NOT NULL,
          completed_at_ms INTEGER NOT NULL,
          local_day_key TEXT NOT NULL,
          FOREIGN KEY (tag_id) REFERENCES tags (id) ON DELETE SET NULL
        )''')
      ..execute(
        'CREATE INDEX idx_sessions_day_key ON focus_sessions (local_day_key)',
      )
      ..execute(
        'CREATE INDEX idx_sessions_completed_at '
        'ON focus_sessions (completed_at_ms)',
      )
      ..execute('''
        CREATE TABLE timer_snapshot (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          status TEXT NOT NULL
            CHECK (status IN ('idle', 'running', 'paused', 'completed')),
          session_type TEXT NOT NULL
            CHECK (session_type IN ('focus', 'shortBreak', 'longBreak')),
          active_tag_id TEXT,
          current_round INTEGER NOT NULL DEFAULT 1,
          total_rounds INTEGER NOT NULL DEFAULT 4,
          planned_duration_ms INTEGER NOT NULL,
          remaining_ms_when_paused INTEGER NOT NULL,
          target_end_epoch_ms INTEGER
        )''');

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final tag in seedTags) {
      batch.insert('tags', {...tag.toMap(), 'created_at_ms': nowMs});
    }
    await batch.commit(noResult: true);
    // New installs take the same path as upgrades, so both end identical.
    await _onUpgrade(db, 1, version);
  }

  /// Only ADD COLUMN, so existing rows stay as they are: no CHECK on
  /// `outcome` (the Dart enum enforces it) and no backfill. Old rows read as
  /// completed with NULL start, cycle and round.
  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      for (final column in const [
        'focus_sessions ADD COLUMN started_at_ms INTEGER',
        'focus_sessions ADD COLUMN cycle_start_ms INTEGER',
        'focus_sessions ADD COLUMN round_number INTEGER',
        'focus_sessions ADD COLUMN total_rounds INTEGER',
        "focus_sessions ADD COLUMN outcome TEXT NOT NULL DEFAULT 'completed'",
        'timer_snapshot ADD COLUMN interval_start_ms INTEGER',
        'timer_snapshot ADD COLUMN cycle_start_ms INTEGER',
      ]) {
        await db.execute('ALTER TABLE $column');
      }
    }
  }
}
