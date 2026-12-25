import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/test_database.dart';

void main() {
  late Database database;

  setUp(() async => database = await openTestDatabase());
  tearDown(() => database.close());

  test('enables foreign keys', () async {
    final rows = await database.rawQuery('PRAGMA foreign_keys');
    expect(rows.single.values.single, 1);
  });

  test('seeds the four preset tags in order', () async {
    final rows = await database.query('tags', orderBy: 'sort_order');
    expect(
      rows.map((row) => (row['name'], row['color_hex'], row['is_custom'])),
      [
        ('Deep Work', 0xFFF4F4F5, 0),
        ('Coding', 0xFF38BDF8, 0),
        ('Study', 0xFFA78BFA, 0),
        ('Reading', 0xFF34D399, 0),
      ],
    );
  });

  test('rejects sessions referencing a missing tag', () async {
    expect(
      insertSession(database, {'id': 's1', 'tag_id': 'missing'}),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('rejects a session without its cycle, round or outcome', () async {
    for (final column in const [
      'cycle_start_ms',
      'round_number',
      'total_rounds',
    ]) {
      expect(
        database.insert('focus_sessions', {
          'id': 's1',
          'session_type': 'focus',
          'planned_duration_sec': 1500,
          'actual_duration_sec': 1500,
          'completed_at_ms': 0,
          'local_day_key': '2026-12-13',
          'cycle_start_ms': 0,
          'round_number': 1,
          'total_rounds': 4,
          'outcome': 'completed',
          column: null,
        }),
        throwsA(isA<DatabaseException>()),
        reason: column,
      );
    }
    expect(
      insertSession(database, {'id': 's2', 'outcome': 'paused'}),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('deleting a tag keeps its sessions untagged', () async {
    await insertSession(database, {'id': 's1', 'tag_id': 'coding'});
    await database.delete('tags', where: 'id = ?', whereArgs: ['coding']);
    final session = (await database.query('focus_sessions')).single;
    expect(session['tag_id'], isNull);
  });

  test('an older database is dropped and replaced by a fresh one', () async {
    sqfliteFfiInit();
    final dir = Directory.systemTemp.createTempSync('pomodoro_db');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/pomodoro.db';
    // An in-memory database cannot be reopened, so use a file.
    final old = await databaseFactoryFfiNoIsolate.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (database, _) async {
          await database.execute(
            'CREATE TABLE tags (id TEXT PRIMARY KEY, name TEXT NOT NULL)',
          );
          await database.execute(
            'CREATE TABLE focus_sessions (id TEXT PRIMARY KEY, extra TEXT)',
          );
          await database.execute(
            'CREATE TABLE timer_snapshot (id INTEGER PRIMARY KEY)',
          );
          await database.insert('tags', {'id': 'mine', 'name': 'Mine'});
          await database.insert('focus_sessions', {'id': 's1'});
          await database.insert('timer_snapshot', {'id': 1});
        },
      ),
    );
    await old.close();

    final upgraded = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    addTearDown(upgraded.close);

    expect(await upgraded.query('focus_sessions'), isEmpty);
    expect(await upgraded.query('timer_snapshot'), isEmpty);
    expect(
      (await upgraded.query(
        'tags',
        orderBy: 'sort_order',
      )).map((row) => row['id']),
      ['deep-work', 'coding', 'study', 'reading'],
    );
    for (final table in const ['tags', 'focus_sessions', 'timer_snapshot']) {
      expect(
        await upgraded.rawQuery('PRAGMA table_info($table)'),
        await database.rawQuery('PRAGMA table_info($table)'),
      );
    }
  });

  test('allows only one timer snapshot row', () async {
    expect(
      database.insert('timer_snapshot', {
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
