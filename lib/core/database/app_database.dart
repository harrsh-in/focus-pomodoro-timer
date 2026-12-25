import 'package:path/path.dart' show join;
import 'package:sqflite/sqflite.dart';

import 'seed_data.dart';

abstract final class AppDatabase {
  static const _fileName = 'pomodoro.db';

  // Owner decision: a new version drops every saved row and starts fresh. There is no migration code, so a schema change means bumping this and editing [_create].
  static const _version = 3;

  // Opens the app database. Tests pass an FFI [factory] and an in-memory [path].
  static Future<Database> open({DatabaseFactory? factory, String? path}) async {
    final openFactory = factory ?? databaseFactory;
    final databasePath =
        path ?? join(await openFactory.getDatabasesPath(), _fileName);
    return openFactory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: _version,
        onConfigure: (database) => database.execute('PRAGMA foreign_keys = ON'),
        onCreate: (database, _) => _create(database),
        onUpgrade: (database, _, _) async {
          for (final table in const [
            'focus_sessions',
            'timer_snapshot',
            'tags',
          ]) {
            await database.execute('DROP TABLE IF EXISTS $table');
          }
          await _create(database);
        },
      ),
    );
  }

  // sqflite runs onCreate and onUpgrade inside a transaction.
  static Future<void> _create(Database database) async {
    final batch = database.batch()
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
          started_at_ms INTEGER,
          cycle_start_ms INTEGER NOT NULL,
          round_number INTEGER NOT NULL,
          total_rounds INTEGER NOT NULL,
          outcome TEXT NOT NULL
            CHECK (outcome IN ('completed', 'skipped', 'stopped')),
          FOREIGN KEY (tag_id) REFERENCES tags (id) ON DELETE SET NULL
        )''')
      ..execute(
        'CREATE INDEX idx_sessions_day_key ON focus_sessions (local_day_key)',
      )
      ..execute(
        'CREATE INDEX idx_sessions_completed_at ON focus_sessions (completed_at_ms)',
      )
      ..execute(
        'CREATE INDEX idx_sessions_cycle_start ON focus_sessions (cycle_start_ms)',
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
          target_end_epoch_ms INTEGER,
          interval_start_ms INTEGER,
          cycle_start_ms INTEGER
        )''');

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    for (final tag in seedTags) {
      batch.insert('tags', {...tag.toMap(), 'created_at_ms': nowMs});
    }
    await batch.commit(noResult: true);
  }
}
