import 'package:sqflite/sqflite.dart';

import '../../../core/domain/timer_models.dart';
import '../../../core/utils/id_generator.dart';

class DuplicateTagNameException implements Exception {
  const DuplicateTagNameException();
}

class TagRepository {
  const TagRepository(this._database);

  final Database _database;

  Future<List<WorkTag>> getAll() async {
    final rows = await _database.query(
      'tags',
      orderBy: 'sort_order ASC, created_at_ms ASC',
    );
    return rows.map(WorkTag.fromMap).toList();
  }

  // Creates a custom tag at the end of the list. Names are unique case-insensitively.
  Future<WorkTag> create({required String name, required int colorHex}) {
    final trimmed = name.trim();
    return _database.transaction((transaction) async {
      final existing = await transaction.query(
        'tags',
        columns: ['id'],
        where: 'name = ? COLLATE NOCASE',
        whereArgs: [trimmed],
        limit: 1,
      );
      if (existing.isNotEmpty) throw const DuplicateTagNameException();

      final maxRow = await transaction.rawQuery(
        'SELECT COALESCE(MAX(sort_order), -1) AS max_order FROM tags',
      );
      final tag = WorkTag(
        id: generateId(),
        name: trimmed,
        colorHex: colorHex,
        isCustom: true,
        sortOrder: (maxRow.first['max_order'] as int) + 1,
      );
      await transaction.insert('tags', {
        ...tag.toMap(),
        'created_at_ms': DateTime.now().millisecondsSinceEpoch,
      });
      return tag;
    });
  }

  // Renames and recolours a tag. Names stay unique case-insensitively, but a tag may change only the case of its own name.
  Future<WorkTag> update(
    String id, {
    required String name,
    required int colorHex,
  }) {
    final trimmed = name.trim();
    return _database.transaction((transaction) async {
      final taken = await transaction.query(
        'tags',
        columns: ['id'],
        where: 'name = ? COLLATE NOCASE AND id != ?',
        whereArgs: [trimmed, id],
        limit: 1,
      );
      if (taken.isNotEmpty) throw const DuplicateTagNameException();
      await transaction.update(
        'tags',
        {'name': trimmed, 'color_hex': colorHex},
        where: 'id = ?',
        whereArgs: [id],
      );
      return WorkTag.fromMap(
        (await transaction.query(
          'tags',
          where: 'id = ?',
          whereArgs: [id],
        )).single,
      );
    });
  }

  // Sessions logged with the tag stay and lose their tag (ON DELETE SET NULL).
  Future<void> delete(String id) =>
      _database.delete('tags', where: 'id = ?', whereArgs: [id]);
}
