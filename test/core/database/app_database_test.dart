import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/test_database.dart';

void main() {
  late Database db;

  setUp(() async => db = await openTestDatabase());
  tearDown(() => db.close());

  test('enables foreign keys', () async {
    final rows = await db.rawQuery('PRAGMA foreign_keys');
    expect(rows.single.values.single, 1);
  });

  test('seeds the four preset tags in order', () async {
    final rows = await db.query('tags', orderBy: 'sort_order');
    expect(rows.map((r) => (r['name'], r['color_hex'], r['is_custom'])), [
      ('Deep Work', 0xFFF4F4F5, 0),
      ('Coding', 0xFF38BDF8, 0),
      ('Study', 0xFFA78BFA, 0),
      ('Reading', 0xFF34D399, 0),
    ]);
  });

  test('rejects sessions referencing a missing tag', () async {
    expect(
      db.insert('focus_sessions', {
        'id': 's1',
        'tag_id': 'missing',
        'session_type': 'focus',
        'planned_duration_sec': 1500,
        'actual_duration_sec': 1500,
        'completed_at_ms': 0,
        'local_day_key': '2026-12-13',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('deleting a tag keeps its sessions untagged', () async {
    await db.insert('focus_sessions', {
      'id': 's1',
      'tag_id': 'coding',
      'session_type': 'focus',
      'planned_duration_sec': 1500,
      'actual_duration_sec': 1500,
      'completed_at_ms': 0,
      'local_day_key': '2026-12-13',
    });
    await db.delete('tags', where: 'id = ?', whereArgs: ['coding']);
    final session = (await db.query('focus_sessions')).single;
    expect(session['tag_id'], isNull);
  });

  test('upgrades a v1 database in place and matches a fresh install', () async {
    sqfliteFfiInit();
    final dir = Directory.systemTemp.createTempSync('pomodoro_db');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/pomodoro.db';
    // An in-memory database cannot be reopened, so use a file.
    final v1 = await databaseFactoryFfiNoIsolate.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE tags (id TEXT PRIMARY KEY, name TEXT NOT NULL UNIQUE, '
            'color_hex INTEGER NOT NULL, is_custom INTEGER NOT NULL DEFAULT 0, '
            'sort_order INTEGER NOT NULL DEFAULT 0, created_at_ms INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE focus_sessions (id TEXT PRIMARY KEY, tag_id TEXT, '
            "session_type TEXT NOT NULL CHECK (session_type IN ('focus', 'shortBreak', 'longBreak')), "
            'planned_duration_sec INTEGER NOT NULL, actual_duration_sec INTEGER NOT NULL, '
            'completed_at_ms INTEGER NOT NULL, local_day_key TEXT NOT NULL, '
            'FOREIGN KEY (tag_id) REFERENCES tags (id) ON DELETE SET NULL)',
          );
          await db.execute(
            'CREATE TABLE timer_snapshot (id INTEGER PRIMARY KEY CHECK (id = 1), '
            "status TEXT NOT NULL CHECK (status IN ('idle', 'running', 'paused', 'completed')), "
            "session_type TEXT NOT NULL CHECK (session_type IN ('focus', 'shortBreak', 'longBreak')), "
            'active_tag_id TEXT, current_round INTEGER NOT NULL DEFAULT 1, '
            'total_rounds INTEGER NOT NULL DEFAULT 4, planned_duration_ms INTEGER NOT NULL, '
            'remaining_ms_when_paused INTEGER NOT NULL, target_end_epoch_ms INTEGER)',
          );
          for (var i = 0; i < 3; i++) {
            await db.insert('focus_sessions', {
              'id': 's$i',
              'session_type': i == 2 ? 'shortBreak' : 'focus',
              'planned_duration_sec': 1500,
              'actual_duration_sec': 1500,
              'completed_at_ms': 1000 + i,
              'local_day_key': '2026-12-13',
            });
          }
          await db.insert('timer_snapshot', {
            'id': 1,
            'status': 'idle',
            'session_type': 'focus',
            'planned_duration_ms': 1500000,
            'remaining_ms_when_paused': 1500000,
          });
        },
      ),
    );
    await v1.close();

    final upgraded = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    addTearDown(upgraded.close);

    final rows = await upgraded.query('focus_sessions', orderBy: 'id');
    expect(rows, hasLength(3));
    for (final row in rows) {
      expect(row['outcome'], 'completed');
      for (final column in const [
        'started_at_ms',
        'cycle_start_ms',
        'round_number',
        'total_rounds',
      ]) {
        expect(row[column], isNull);
      }
      expect(row['actual_duration_sec'], 1500);
    }
    final snapshot = (await upgraded.query('timer_snapshot')).single;
    expect(snapshot['interval_start_ms'], isNull);
    expect(snapshot['cycle_start_ms'], isNull);

    for (final table in const ['focus_sessions', 'timer_snapshot']) {
      expect(
        await upgraded.rawQuery('PRAGMA table_info($table)'),
        await db.rawQuery('PRAGMA table_info($table)'),
      );
    }
  });

  test('allows only one timer snapshot row', () async {
    expect(
      db.insert('timer_snapshot', {
        'id': 2,
        'status': 'idle',
        'session_type': 'focus',
        'planned_duration_ms': 1,
        'remaining_ms_when_paused': 1,
      }),
      throwsA(isA<DatabaseException>()),
    );
  });
}
