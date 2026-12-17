import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hime/core/data/drift_chat_repository.dart';
import 'package:hime/core/data/drift_data_repository.dart';
import 'package:hime/core/data/drift_schedule_repository.dart';
import 'package:hime/core/database/app_database.dart';
import 'package:hime/core/models/chat_mode.dart';
import 'package:hime/core/models/data_item.dart';
import 'package:hime/core/models/message.dart';
import 'package:hime/core/notifications/reminder_scheduler.dart';

import 'fakes.dart';

void main() {
  const actions = NotificationActionLabels(
    done: 'Done',
    snooze: '+15',
    skip: 'Skip',
  );
  late AppDatabase db;
  late FakeScheduler scheduler;

  setUp(() {
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    scheduler = FakeScheduler();
  });

  tearDown(() => db.close());

  test('чат, сообщение и превью списка', () async {
    final chats = DriftChatRepository(db, scheduler);
    final id = await chats.createChat(
      title: '  Учёба  ',
      mode: ChatMode.schedule,
      description: '   ',
    );

    final saved = await chats.getChat(id);
    expect(saved!.title, 'Учёба');
    expect(saved.description, isNull);

    await chats.addMessage(chatId: id, text: 'привет');
    await chats.addMessage(
      chatId: id,
      text: 'ответ бота',
      role: MessageRole.bot,
    );

    final summaries = await chats.watchChats().first;
    expect(summaries, hasLength(1));
    expect(summaries.single.lastMessage, 'ответ бота');

    final messages = await chats.watchMessages(id).first;
    expect(messages.map((m) => m.text), ['привет', 'ответ бота']);
  });

  test(
    'удаление чата каскадно чистит сообщения и снимает будильники',
    () async {
      final chats = DriftChatRepository(db, scheduler);
      final schedules = DriftScheduleRepository(db, scheduler);
      final id = await chats.createChat(title: 'Утро', mode: ChatMode.schedule);

      await chats.addMessage(chatId: id, text: 'текст');
      final event = await schedules.add(
        chatId: id,
        action: 'Зарядка',
        timeMinutes: 7 * 60,
        weekdaysMask: 127,
        notificationTitle: 'Пора',
        notificationBody: 'Открой чат',
        notificationActions: actions,
      );
      expect(scheduler.scheduled, [event.id]);

      await chats.deleteChat(id);

      expect(await db.select(db.messages).get(), isEmpty);
      expect(await db.select(db.scheduleEvents).get(), isEmpty);
      expect(scheduler.cancelled, contains(event.id));
    },
  );

  test('поиск по данным через FTS5 находит и обновляет записи', () async {
    final data = DriftDataRepository(db);
    final id = await data.add(
      type: DataType.note,
      title: 'Книга',
      content: 'Читать каждый день по двадцать страниц',
    );

    expect(await data.search('книга'), hasLength(1));
    expect(await data.search('страниц'), hasLength(1));
    expect(await data.search('философия'), isEmpty);

    // FTS-синтаксис из пользовательского ввода не должен ронять запрос.
    expect(await data.search('"'), isEmpty);

    await (db.update(db.dataItems)..where((t) => t.id.equals(id))).write(
      const DataItemsCompanion(content: Value('Совсем другой текст')),
    );

    final byNew = await data.search('другой');
    expect(byNew, hasLength(1));
    expect(byNew.single.title, 'Книга');
  });

  test('таблицы и код тоже сохраняются как объекты данных', () async {
    final data = DriftDataRepository(db);
    await data.add(
      type: DataType.code,
      title: 'Сниппет',
      content: 'void main() {}',
    );
    await data.add(
      type: DataType.table,
      title: 'Бюджет',
      content: 'месяц | сумма',
    );

    final all = await data.watchAll().first;
    expect(all.map((item) => item.type).toSet(), {
      DataType.code,
      DataType.table,
    });
  });

  test(
    'теги нормализуются, обновляются и чистятся вместе с объектами',
    () async {
      final data = DriftDataRepository(db);
      final id = await data.add(
        type: DataType.note,
        title: 'Заметка',
        tags: [' Учёба ', '#книги', 'УЧЁБА', ''],
      );

      var all = await data.watchAll().first;
      expect(all.single.tags, ['книги', 'учёба']);
      expect(await db.select(db.tags).get(), hasLength(2));

      all = await data.search('заметка');
      expect(all.single.tags, ['книги', 'учёба']);

      final item = (await data.getById(id))!;
      await data.update(
        DataItem(
          id: item.id,
          type: item.type,
          title: item.title,
          tags: const ['новое'],
          createdAt: item.createdAt,
          updatedAt: item.updatedAt,
        ),
      );
      expect((await data.getById(id))!.tags, ['новое']);
      expect((await db.select(db.tags).get()).map((tag) => tag.name), [
        'новое',
      ]);

      await data.delete(id);
      expect(await db.select(db.tags).get(), isEmpty);
      expect(await db.select(db.dataItemTags).get(), isEmpty);
    },
  );

  test(
    'прикрепление объекта к чату создаёт карточку, открепление убирает её',
    () async {
      final chats = DriftChatRepository(db, scheduler);
      final data = DriftDataRepository(db);
      final chatId = await chats.createChat(
        title: 'Учёба',
        mode: ChatMode.schedule,
      );
      final itemId = await data.add(type: DataType.note, title: 'Конспект');
      final item = (await data.getById(itemId))!;

      await data.attachToChat(chatId: chatId, item: item);
      await data.attachToChat(chatId: chatId, item: item);

      expect(await db.select(db.chatDataLinks).get(), hasLength(1));
      var messages = await chats.watchMessages(chatId).first;
      expect(messages, hasLength(1));
      expect(messages.single.kind, MessageKind.card);
      expect(messages.single.refId, itemId);

      await data.detachFromChat(chatId: chatId, dataItemId: itemId);

      expect(await db.select(db.chatDataLinks).get(), isEmpty);
      messages = await chats.watchMessages(chatId).first;
      expect(messages, isEmpty);

      // Удаление объекта убирает его карточки из лент и связь с чатом.
      await data.attachToChat(chatId: chatId, item: item);
      await data.delete(itemId);
      expect(await db.select(db.chatDataLinks).get(), isEmpty);
      expect(await db.select(db.messages).get(), isEmpty);
    },
  );
}
