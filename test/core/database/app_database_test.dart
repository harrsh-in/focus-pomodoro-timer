import 'package:flutter_test/flutter_test.dart';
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
