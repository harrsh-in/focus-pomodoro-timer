import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/timer/data/tag_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../helpers/test_database.dart';

void main() {
  late Database db;
  late TagRepository repo;

  setUp(() async {
    db = await openTestDatabase();
    repo = TagRepository(db);
  });
  tearDown(() => db.close());

  test('lists preset tags in sort order', () async {
    final tags = await repo.getAll();
    expect(tags.map((t) => t.id), ['deep-work', 'coding', 'study', 'reading']);
    expect(tags.every((t) => !t.isCustom), isTrue);
  });

  test('creates a trimmed custom tag at the end', () async {
    final created = await repo.create(name: '  Writing ', colorHex: 0xFFF87171);
    expect(created.name, 'Writing');
    expect(created.isCustom, isTrue);
    expect(created.sortOrder, 4);

    final tags = await repo.getAll();
    expect(tags.last.id, created.id);
    expect(tags.last.colorHex, 0xFFF87171);
  });

  test('renames and recolours a tag', () async {
    final tag = await repo.update(
      'coding',
      name: ' Code ',
      colorHex: 0xFFF87171,
    );
    expect(tag.name, 'Code');
    expect(tag.colorHex, 0xFFF87171);
    expect((await repo.getAll()).map((t) => t.name), contains('Code'));
    // A tag may change the case of its own name.
    expect(
      (await repo.update('coding', name: 'CODE', colorHex: 1)).name,
      'CODE',
    );
  });

  test('rejects renaming to another tag name regardless of case', () async {
    expect(
      repo.update('coding', name: 'STUDY', colorHex: 0xFF000000),
      throwsA(isA<DuplicateTagNameException>()),
    );
    expect(
      (await repo.getAll()).firstWhere((t) => t.id == 'coding').name,
      'Coding',
    );
  });

  test('deleting a tag keeps its sessions without a tag', () async {
    await db.insert('focus_sessions', {
      'id': 's1',
      'tag_id': 'coding',
      'session_type': 'focus',
      'planned_duration_sec': 1500,
      'actual_duration_sec': 1500,
      'completed_at_ms': 0,
      'local_day_key': '2026-12-13',
    });
    await repo.delete('coding');
    expect((await repo.getAll()).map((t) => t.id), isNot(contains('coding')));
    expect((await db.query('focus_sessions')).single['tag_id'], isNull);
  });

  test('rejects a duplicate name regardless of case', () async {
    expect(
      repo.create(name: 'coding', colorHex: 0xFF000000),
      throwsA(isA<DuplicateTagNameException>()),
    );
  });
}
