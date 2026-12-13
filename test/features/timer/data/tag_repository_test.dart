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

  test('rejects a duplicate name regardless of case', () async {
    expect(
      repo.create(name: 'coding', colorHex: 0xFF000000),
      throwsA(isA<DuplicateTagNameException>()),
    );
  });
}
