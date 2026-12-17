import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../models/chat.dart';
import '../models/chat_mode.dart';
import '../models/message.dart';
import '../notifications/reminder_scheduler.dart';
import 'chat_repository.dart';
import 'mappers.dart';

class DriftChatRepository implements ChatRepository {
  DriftChatRepository(this._db, this._scheduler);

  final AppDatabase _db;
  final ReminderScheduler _scheduler;
  final _uuid = const Uuid();

  @override
  Stream<List<ChatSummary>> watchChats() {
    const sql = '''
      SELECT c.*, m.body AS lastText, m.created_at AS lastMessageAt
      FROM chats c
      LEFT JOIN messages m ON m.id = (
        SELECT id FROM messages
        WHERE chat_id = c.id
        ORDER BY created_at DESC
        LIMIT 1
      )
      WHERE c.archived = 0
      ORDER BY c.pinned DESC, COALESCE(m.created_at, c.created_at) DESC
    ''';
    return _db
        .customSelect(sql, readsFrom: {_db.chats, _db.messages})
        .watch()
        .map(
          (rows) => rows.map((row) {
            return ChatSummary(
              chat: _db.chats.map(row.data).toDomain(),
              lastMessage: row.readNullable<String>('lastText'),
              lastMessageAt: _dateTimeFromDb(row.data['lastMessageAt']),
            );
          }).toList(),
        );
  }

  @override
  Stream<Chat?> watchChat(String chatId) =>
      (_db.select(_db.chats)..where((t) => t.id.equals(chatId)))
          .watchSingleOrNull()
          .map((row) => row?.toDomain());

  @override
  Stream<List<Message>> watchMessages(String chatId) {
    final query = _db.select(_db.messages)
      ..where((t) => t.chatId.equals(chatId))
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.watch().map((rows) => rows.map((r) => r.toDomain()).toList());
  }

  @override
  Future<Chat?> getChat(String chatId) async {
    final query = _db.select(_db.chats)..where((t) => t.id.equals(chatId));
    final row = await query.getSingleOrNull();
    return row?.toDomain();
  }

  @override
  Future<String> createChat({
    required String title,
    required ChatMode mode,
    String? description,
    String? avatarPath,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await _db
        .into(_db.chats)
        .insert(
          ChatsCompanion.insert(
            id: id,
            title: title.trim(),
            mode: mode.id,
            createdAt: now,
            updatedAt: now,
            description: Value(_clean(description)),
            avatarPath: Value(_clean(avatarPath)),
          ),
        );
    return id;
  }

  @override
  Future<void> addMessage({
    required String chatId,
    required String text,
    MessageRole role = MessageRole.user,
    MessageKind kind = MessageKind.text,
  }) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      await _db
          .into(_db.messages)
          .insert(
            MessagesCompanion.insert(
              id: _uuid.v4(),
              chatId: chatId,
              role: role.name,
              kind: kind.name,
              body: text,
              createdAt: now,
            ),
          );
      await (_db.update(_db.chats)..where((t) => t.id.equals(chatId))).write(
        ChatsCompanion(updatedAt: Value(now)),
      );
    });
  }

  @override
  Future<void> deleteChat(String chatId) async {
    // Сначала снимаем будильники: после каскадного удаления событий уже нет.
    final events = await (_db.select(
      _db.scheduleEvents,
    )..where((t) => t.chatId.equals(chatId))).get();
    for (final event in events) {
      await _scheduler.cancel(event.toDomain());
    }
    await (_db.delete(_db.chats)..where((t) => t.id.equals(chatId))).go();
  }

  static DateTime? _dateTimeFromDb(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value * 1000);
    return null;
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
