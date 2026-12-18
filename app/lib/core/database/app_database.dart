import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

@DataClassName('ChatRow')
class Chats extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get avatarPath => text().nullable()();
  TextColumn get mode => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  BoolColumn get muted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('MessageRow')
class Messages extends Table {
  TextColumn get id => text()();
  TextColumn get chatId =>
      text().references(Chats, #id, onDelete: KeyAction.cascade)();
  TextColumn get role => text()();
  TextColumn get kind => text()();
  TextColumn get body => text()();
  DateTimeColumn get createdAt => dateTime()();

  /// Id события расписания для сообщений-напоминаний.
  TextColumn get refId => text().nullable()();

  /// Решение пользователя по напоминанию: done / snoozed / skipped.
  TextColumn get action => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ScheduleEventRow')
class ScheduleEvents extends Table {
  TextColumn get id => text()();
  TextColumn get chatId =>
      text().references(Chats, #id, onDelete: KeyAction.cascade)();
  TextColumn get action => text()();
  IntColumn get timeMinutes => integer()();
  IntColumn get weekdaysMask => integer()();
  DateTimeColumn get oneOffDate => dateTime().nullable()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('DataItemRow')
class DataItems extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get content => text().nullable()();
  TextColumn get sourceUrl => text().nullable()();
  TextColumn get filePath => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TagRow')
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('DataItemTagRow')
class DataItemTags extends Table {
  TextColumn get dataItemId =>
      text().references(DataItems, #id, onDelete: KeyAction.cascade)();
  TextColumn get tagId =>
      text().references(Tags, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {dataItemId, tagId};
}

@DataClassName('ChatDataLinkRow')
class ChatDataLinks extends Table {
  TextColumn get chatId =>
      text().references(Chats, #id, onDelete: KeyAction.cascade)();
  TextColumn get dataItemId =>
      text().references(DataItems, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {chatId, dataItemId};
}

/// Метаданные контейнера повторения (сам контейнер — `data_items` типа card).
@DataClassName('RepetitionContainerRow')
class RepetitionContainers extends Table {
  TextColumn get dataItemId =>
      text().references(DataItems, #id, onDelete: KeyAction.cascade)();
  TextColumn get scheduling => text().withDefault(const Constant('srs'))();
  IntColumn get manualIntervalDays =>
      integer().withDefault(const Constant(1))();
  IntColumn get dailyLimit => integer().withDefault(const Constant(20))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {dataItemId};
}

/// Карточка повторения «вопрос — ответ».
@DataClassName('RepeatItemRow')
class RepeatItems extends Table {
  TextColumn get id => text()();
  TextColumn get containerId =>
      text().references(DataItems, #id, onDelete: KeyAction.cascade)();
  TextColumn get front => text()();
  TextColumn get back => text()();
  TextColumn get state => text().withDefault(const Constant('new'))();
  DateTimeColumn get dueAt => dateTime()();
  IntColumn get intervalDays => integer().withDefault(const Constant(0))();
  RealColumn get ease => real().withDefault(const Constant(2.5))();
  IntColumn get reps => integer().withDefault(const Constant(0))();
  IntColumn get lapses => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// История ответов для SRS.
@DataClassName('ReviewLogRow')
class ReviewLogs extends Table {
  TextColumn get id => text()();
  TextColumn get itemId =>
      text().references(RepeatItems, #id, onDelete: KeyAction.cascade)();
  TextColumn get rating => text()();
  DateTimeColumn get answeredAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Класс строки списка чатов: чат + последнее сообщение.
class ChatWithLast {
  const ChatWithLast({required this.chat, this.lastText, this.lastMessageAt});

  final ChatRow chat;
  final String? lastText;
  final DateTime? lastMessageAt;
}

@DriftDatabase(
  tables: [
    Chats,
    Messages,
    ScheduleEvents,
    DataItems,
    Tags,
    DataItemTags,
    ChatDataLinks,
    RepetitionContainers,
    RepeatItems,
    ReviewLogs,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'hime'));

  /// Для тестов можно передать собственный executor.
  AppDatabase.withExecutor(super.executor);

  @override
  int get schemaVersion => 4;

  /// Даты храним текстом ISO-8601: это сохраняет микросекунды и даёт
  /// корректный порядок сообщений, отправленных в одну секунду.
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createFullTextSearch();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(messages, messages.refId);
        await m.addColumn(messages, messages.action);
      }
      if (from < 3) {
        await m.createTable(tags);
        await m.createTable(dataItemTags);
        await m.createTable(chatDataLinks);
      }
      if (from < 4) {
        await m.createTable(repetitionContainers);
        await m.createTable(repeatItems);
        await m.createTable(reviewLogs);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// FTS5-таблица и триггеры. Хранит копию текстовых полей для быстрого поиска.
  Future<void> _createFullTextSearch() async {
    await customStatement(
      "CREATE VIRTUAL TABLE IF NOT EXISTS data_items_fts USING fts5("
      "title, description, content, content='data_items', content_rowid='rowid')",
    );
    await customStatement(
      "CREATE TRIGGER IF NOT EXISTS data_items_ai AFTER INSERT ON data_items BEGIN "
      "INSERT INTO data_items_fts(rowid, title, description, content) "
      "VALUES (new.rowid, new.title, coalesce(new.description,''), coalesce(new.content,'')); "
      'END;',
    );
    await customStatement(
      "CREATE TRIGGER IF NOT EXISTS data_items_ad AFTER DELETE ON data_items BEGIN "
      "INSERT INTO data_items_fts(data_items_fts, rowid, title, description, content) "
      "VALUES('delete', old.rowid, old.title, coalesce(old.description,''), coalesce(old.content,'')); "
      'END;',
    );
    await customStatement(
      "CREATE TRIGGER IF NOT EXISTS data_items_au AFTER UPDATE ON data_items BEGIN "
      "INSERT INTO data_items_fts(data_items_fts, rowid, title, description, content) "
      "VALUES('delete', old.rowid, old.title, coalesce(old.description,''), coalesce(old.content,'')); "
      "INSERT INTO data_items_fts(rowid, title, description, content) "
      "VALUES (new.rowid, new.title, coalesce(new.description,''), coalesce(new.content,'')); "
      'END;',
    );
  }

  /// Простой поиск по «Данным» через FTS5.
  Future<List<DataItemRow>> searchData(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    // Пользовательский ввод не должен ломать синтаксис FTS5: оборачиваем
    // каждый токен в кавычки и экранируем внутренние кавычки.
    final safeQuery = trimmed
        .split(RegExp(r'\s+'))
        .where((token) => token.isNotEmpty)
        .map((token) => '"${token.replaceAll('"', '""')}"')
        .join(' ');
    if (safeQuery.isEmpty) return const [];

    final rows = await customSelect(
      'SELECT d.* FROM data_items d '
      'JOIN data_items_fts f ON f.rowid = d.rowid '
      'WHERE data_items_fts MATCH ? ORDER BY rank LIMIT 100',
      variables: [Variable.withString(safeQuery)],
      readsFrom: {dataItems},
    ).get();
    return rows.map((row) => dataItems.map(row.data)).toList();
  }
}
