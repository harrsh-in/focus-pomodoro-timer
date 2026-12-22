import 'package:sqflite/sqflite.dart';

import '../../../core/utils/id_generator.dart';
import '../domain/timer_models.dart';

class DuplicateTagNameException implements Exception {
  final String name;
  const DuplicateTagNameException(this.name);

  @override
  String toString() => 'A tag named "$name" already exists.';
}

class TagRepository {
  final Database _db;

  const TagRepository(this._db);

  Future<List<WorkTag>> getAll() async {
    final rows = await _db.query(
      'tags',
      orderBy: 'sort_order ASC, created_at_ms ASC',
    );
    return rows.map(WorkTag.fromMap).toList();
  }

  /// Creates a custom tag at the end of the list. Names are unique
  /// case-insensitively.
  Future<WorkTag> create({required String name, required int colorHex}) {
    final trimmed = name.trim();
    return _db.transaction((txn) async {
      final existing = await txn.query(
        'tags',
        columns: ['id'],
        where: 'name = ? COLLATE NOCASE',
        whereArgs: [trimmed],
        limit: 1,
      );
      if (existing.isNotEmpty) throw DuplicateTagNameException(trimmed);

      final maxRow = await txn.rawQuery(
        'SELECT COALESCE(MAX(sort_order), -1) AS max_order FROM tags',
      );
      final tag = WorkTag(
        id: generateId(),
        name: trimmed,
        colorHex: colorHex,
        isCustom: true,
        sortOrder: (maxRow.first['max_order']! as int) + 1,
      );
      await txn.insert('tags', {
        ...tag.toMap(),
        'created_at_ms': DateTime.now().millisecondsSinceEpoch,
      });
      return tag;
    });
  }

  /// Renames and recolours a tag. Names stay unique case-insensitively, but
  /// a tag may change only the case of its own name.
  Future<WorkTag> update(
    String id, {
    required String name,
    required int colorHex,
  }) {
    final trimmed = name.trim();
    return _db.transaction((txn) async {
      final taken = await txn.query(
        'tags',
        columns: ['id'],
        where: 'name = ? COLLATE NOCASE AND id != ?',
        whereArgs: [trimmed, id],
        limit: 1,
      );
      if (taken.isNotEmpty) throw DuplicateTagNameException(trimmed);
      await txn.update(
        'tags',
        {'name': trimmed, 'color_hex': colorHex},
        where: 'id = ?',
        whereArgs: [id],
      );
      return WorkTag.fromMap(
        (await txn.query('tags', where: 'id = ?', whereArgs: [id])).single,
      );
    });
  }

  /// Sessions logged with the tag stay and lose their tag (ON DELETE SET
  /// NULL).
  Future<void> delete(String id) =>
      _db.delete('tags', where: 'id = ?', whereArgs: [id]);
}
