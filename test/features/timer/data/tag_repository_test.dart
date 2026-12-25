import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/timer/data/tag_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../helpers/test_database.dart';

void main() {
  late Database database;
  late TagRepository repository;

  setUp(() async {
    database = await openTestDatabase();
    repository = TagRepository(database);
  });
  tearDown(() => database.close());

  test('lists preset tags in sort order', () async {
    final tags = await repository.getAll();
    expect(tags.map((tag) => tag.id), [
      'deep-work',
      'coding',
      'study',
      'reading',
    ]);
    expect(tags.every((tag) => !tag.isCustom), isTrue);
  });

  test('creates a trimmed custom tag at the end', () async {
    final created = await repository.create(
      name: '  Writing ',
      colorHex: 0xFFF87171,
    );
    expect(created.name, 'Writing');
    expect(created.isCustom, isTrue);
    expect(created.sortOrder, 4);

    final tags = await repository.getAll();
    expect(tags.last.id, created.id);
    expect(tags.last.colorHex, 0xFFF87171);
  });

  test('renames and recolours a tag', () async {
    final tag = await repository.update(
      'coding',
      name: ' Code ',
      colorHex: 0xFFF87171,
    );
    expect(tag.name, 'Code');
    expect(tag.colorHex, 0xFFF87171);
    expect(
      (await repository.getAll()).map((tag) => tag.name),
      contains('Code'),
    );
    // A tag may change the case of its own name.
    expect(
      (await repository.update('coding', name: 'CODE', colorHex: 1)).name,
      'CODE',
    );
  });

  test('rejects renaming to another tag name regardless of case', () async {
    expect(
      repository.update('coding', name: 'STUDY', colorHex: 0xFF000000),
      throwsA(isA<DuplicateTagNameException>()),
    );
    expect(
      (await repository.getAll()).firstWhere((tag) => tag.id == 'coding').name,
      'Coding',
    );
  });

  test('deleting a tag keeps its sessions without a tag', () async {
    await insertSession(database, {
      'id': 's1',
      'tag_id': 'coding',
      'session_type': 'focus',
      'planned_duration_sec': 1500,
      'actual_duration_sec': 1500,
      'completed_at_ms': 0,
      'local_day_key': '2026-12-13',
    });
    await repository.delete('coding');
    expect(
      (await repository.getAll()).map((tag) => tag.id),
      isNot(contains('coding')),
    );
    expect((await database.query('focus_sessions')).single['tag_id'], isNull);
  });

  test('rejects a duplicate name regardless of case', () async {
    expect(
      repository.create(name: 'coding', colorHex: 0xFF000000),
      throwsA(isA<DuplicateTagNameException>()),
    );
  });
}
