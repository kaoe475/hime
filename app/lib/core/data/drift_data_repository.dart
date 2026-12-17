import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../models/data_item.dart';
import '../models/message.dart';
import 'data_repository.dart';
import 'mappers.dart';

class DriftDataRepository implements DataRepository {
  DriftDataRepository(this._db);

  final AppDatabase _db;
  final _uuid = const Uuid();

  @override
  Stream<List<DataItem>> watchAll() {
    const sql = '''
      SELECT d.*, (
        SELECT group_concat(t.name, char(31))
        FROM data_item_tags dit
        JOIN tags t ON t.id = dit.tag_id
        WHERE dit.data_item_id = d.id
      ) AS tagNames
      FROM data_items d
      ORDER BY d.updated_at DESC
    ''';
    return _db
        .customSelect(
          sql,
          readsFrom: {_db.dataItems, _db.tags, _db.dataItemTags},
        )
        .watch()
        .map(
          (rows) => rows.map((row) {
            return _db.dataItems.map(row.data).toDomain(
              tags: _splitTagNames(row.readNullable<String>('tagNames')),
            );
          }).toList(),
        );
  }

  @override
  Future<String> add({
    required DataType type,
    required String title,
    String? description,
    String? content,
    String? sourceUrl,
    String? filePath,
    List<String> tags = const [],
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await _db.transaction(() async {
      await _db
          .into(_db.dataItems)
          .insert(
            DataItemsCompanion.insert(
              id: id,
              type: type.id,
              title: title.trim(),
              createdAt: now,
              updatedAt: now,
              description: Value(_clean(description)),
              content: Value(_clean(content)),
              sourceUrl: Value(_clean(sourceUrl)),
              filePath: Value(_clean(filePath)),
            ),
          );
      await _setTags(id, tags);
    });
    return id;
  }

  @override
  Future<void> update(DataItem item) async {
    await _db.transaction(() async {
      await (_db.update(_db.dataItems)..where((t) => t.id.equals(item.id)))
          .write(
            DataItemsCompanion(
              type: Value(item.type.id),
              title: Value(item.title.trim()),
              description: Value(_clean(item.description)),
              content: Value(_clean(item.content)),
              sourceUrl: Value(_clean(item.sourceUrl)),
              filePath: Value(_clean(item.filePath)),
              updatedAt: Value(DateTime.now()),
            ),
          );
      await _setTags(item.id, item.tags);
    });
  }

  @override
  Future<DataItem?> getById(String id) async {
    final row = await (_db.select(
      _db.dataItems,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    final tags = await _tagNamesFor({id});
    return row.toDomain(tags: tags[id] ?? const []);
  }

  @override
  Future<void> delete(String id) async {
    await _db.transaction(() async {
      await (_db.delete(_db.messages)
            ..where(
              (t) => t.kind.equals(MessageKind.card.name) & t.refId.equals(id),
            ))
          .go();
      await (_db.delete(_db.dataItems)..where((t) => t.id.equals(id))).go();
      await _cleanupOrphanTags();
    });
  }

  @override
  Future<List<DataItem>> search(String query) async {
    final rows = await _db.searchData(query);
    if (rows.isEmpty) return const [];
    final tags = await _tagNamesFor(rows.map((row) => row.id).toSet());
    return rows
        .map((row) => row.toDomain(tags: tags[row.id] ?? const []))
        .toList();
  }

  @override
  Future<void> attachToChat({
    required String chatId,
    required DataItem item,
  }) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      final existing = await (_db.select(_db.chatDataLinks)..where(
            (t) =>
                t.chatId.equals(chatId) & t.dataItemId.equals(item.id),
          ))
          .getSingleOrNull();
      if (existing != null) return;
      await _db
          .into(_db.chatDataLinks)
          .insert(
            ChatDataLinksCompanion.insert(
              chatId: chatId,
              dataItemId: item.id,
              createdAt: now,
            ),
          );
      await _db
          .into(_db.messages)
          .insert(
            MessagesCompanion.insert(
              id: _uuid.v4(),
              chatId: chatId,
              role: MessageRole.bot.name,
              kind: MessageKind.card.name,
              body: item.title,
              createdAt: now,
              refId: Value(item.id),
            ),
          );
      await (_db.update(_db.chats)..where((t) => t.id.equals(chatId))).write(
        ChatsCompanion(updatedAt: Value(now)),
      );
    });
  }

  @override
  Future<void> detachFromChat({
    required String chatId,
    required String dataItemId,
  }) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      await (_db.delete(_db.chatDataLinks)..where(
            (t) =>
                t.chatId.equals(chatId) & t.dataItemId.equals(dataItemId),
          ))
          .go();
      await (_db.delete(_db.messages)..where(
            (t) =>
                t.chatId.equals(chatId) &
                t.kind.equals(MessageKind.card.name) &
                t.refId.equals(dataItemId),
          ))
          .go();
      await (_db.update(_db.chats)..where((t) => t.id.equals(chatId))).write(
        ChatsCompanion(updatedAt: Value(now)),
      );
    });
  }

  Future<void> _setTags(String itemId, Iterable<String> rawTags) async {
    final names = normalizeTags(rawTags);
    await (_db.delete(_db.dataItemTags)
          ..where((t) => t.dataItemId.equals(itemId)))
        .go();
    for (final name in names) {
      var tag = await (_db.select(
        _db.tags,
      )..where((t) => t.name.equals(name))).getSingleOrNull();
      if (tag == null) {
        final id = _uuid.v4();
        await _db
            .into(_db.tags)
            .insert(
              TagsCompanion.insert(
                id: id,
                name: name,
                createdAt: DateTime.now(),
              ),
            );
        tag = await (_db.select(
          _db.tags,
        )..where((t) => t.id.equals(id))).getSingle();
      }
      await _db
          .into(_db.dataItemTags)
          .insert(
            DataItemTagsCompanion.insert(
              dataItemId: itemId,
              tagId: tag.id,
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    await _cleanupOrphanTags();
  }

  Future<void> _cleanupOrphanTags() async {
    await _db.customStatement(
      'DELETE FROM tags WHERE id NOT IN (SELECT tag_id FROM data_item_tags)',
    );
  }

  Future<Map<String, List<String>>> _tagNamesFor(Set<String> itemIds) async {
    if (itemIds.isEmpty) return const {};
    final rows = await _db.customSelect(
      'SELECT dit.data_item_id AS itemId, t.name AS name '
      'FROM data_item_tags dit JOIN tags t ON t.id = dit.tag_id',
    ).get();
    final result = <String, List<String>>{};
    for (final row in rows) {
      final itemId = row.read<String>('itemId');
      if (!itemIds.contains(itemId)) continue;
      result.putIfAbsent(itemId, () => []).add(row.read<String>('name'));
    }
    for (final names in result.values) {
      names.sort();
    }
    return result;
  }

  static List<String> _splitTagNames(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    final names = raw
        .split(String.fromCharCode(31))
        .where((name) => name.isNotEmpty)
        .toList()
      ..sort();
    return names;
  }

  /// Приводит теги к единому виду: нижний регистр, без `#`, без повторов.
  static List<String> normalizeTags(Iterable<String> rawTags) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in rawTags) {
      for (final part in raw.split(',')) {
        var name = part.trim().toLowerCase();
        while (name.startsWith('#')) {
          name = name.substring(1).trim();
        }
        name = name.replaceAll(RegExp(r'\s+'), ' ');
        if (name.isEmpty) continue;
        if (name.length > 40) name = name.substring(0, 40).trim();
        if (name.isEmpty || !seen.add(name)) continue;
        result.add(name);
        if (result.length >= 20) return result;
      }
    }
    return result;
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
