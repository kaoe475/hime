import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hime/core/data/drift_chat_repository.dart';
import 'package:hime/core/data/drift_schedule_repository.dart';
import 'package:hime/core/database/app_database.dart';
import 'package:hime/core/i18n/app_strings.dart';
import 'package:hime/core/models/chat_mode.dart';
import 'package:hime/core/models/message.dart';
import 'package:hime/core/models/reminder_action.dart';
import 'package:hime/core/notifications/reminder_scheduler.dart';
import 'package:hime/core/services/reminder_service.dart';

import 'fakes.dart';

void main() {
  const actions = NotificationActionLabels(
    done: 'Сделано',
    snooze: '+15 мин',
    skip: 'Пропустить',
  );
  const strings = AppStrings('ru');

  late AppDatabase db;
  late FakeScheduler scheduler;
  late MemorySettingsRepository settings;
  late ReminderService service;

  setUp(() {
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    scheduler = FakeScheduler();
    settings = MemorySettingsRepository();
    service = ReminderService(
      db: db,
      scheduler: scheduler,
      settingsRepository: settings,
      strings: strings,
    );
  });

  tearDown(() => db.close());

  Future<({String chatId, String eventId})> seed({
    int timeMinutes = 20 * 60,
    int weekdaysMask = 127,
    DateTime? oneOffDate,
    String action = 'Читать 20 страниц',
  }) async {
    final chats = DriftChatRepository(db, scheduler);
    final schedules = DriftScheduleRepository(db, scheduler);
    final chatId = await chats.createChat(
      title: 'Учёба',
      mode: ChatMode.schedule,
    );
    final event = await schedules.add(
      chatId: chatId,
      action: action,
      timeMinutes: timeMinutes,
      weekdaysMask: weekdaysMask,
      oneOffDate: oneOffDate,
      notificationTitle: 'Пора',
      notificationBody: 'Открой чат',
      notificationActions: actions,
    );
    return (chatId: chatId, eventId: event.id);
  }

  test('первый вызов materializeDue только ставит курсор', () async {
    final seeded = await seed();
    final start = DateTime(2026, 12, 14, 19);
    expect(await service.materializeDue(now: start), 0);
    expect(settings.reminderCursor, start);
    expect(await db.select(db.messages).get(), isEmpty);
    expect(seeded.eventId, isNotEmpty);
  });

  test('сработавшие события попадают в ленту без дублей', () async {
    final seeded = await seed();
    await service.materializeDue(now: DateTime(2026, 12, 14, 19));
    await service.materializeDue(now: DateTime(2026, 12, 14, 20, 1));

    final first = await db.select(db.messages).get();
    expect(first, hasLength(1));
    final row = first.single;
    expect(row.chatId, seeded.chatId);
    expect(row.role, MessageRole.bot.name);
    expect(row.kind, MessageKind.reminder.name);
    expect(row.body, 'Читать 20 страниц');
    expect(row.refId, seeded.eventId);
    expect(row.action, isNull);
    expect(row.createdAt, DateTime(2026, 12, 14, 20));

    // Повторный вызов не создаёт дубль.
    expect(await service.materializeDue(now: DateTime(2026, 12, 14, 20, 5)), 0);
    expect(await db.select(db.messages).get(), hasLength(1));

    // Следующий день — новое срабатывание.
    expect(await service.materializeDue(now: DateTime(2026, 12, 15, 20, 1)), 1);
    expect(await db.select(db.messages).get(), hasLength(2));
  });

  test('«Сделано» отмечает напоминание и пишет подтверждение', () async {
    final seeded = await seed();
    await service.materializeDue(now: DateTime(2026, 12, 14, 19));
    await service.materializeDue(now: DateTime(2026, 12, 14, 20, 1));

    final messages = DriftChatRepository(db, scheduler);
    await service.applyAction(
      ReminderAction.done,
      eventId: seeded.eventId,
      now: DateTime(2026, 12, 14, 20, 14),
    );

    final items = await messages.watchMessages(seeded.chatId).first;
    expect(items, hasLength(2));
    expect(items[0].kind, MessageKind.reminder);
    expect(items[0].action, ReminderAction.done);
    expect(items[1].role, MessageRole.bot);
    expect(items[1].kind, MessageKind.text);
    expect(items[1].text, '✅ Отмечено в 20:14');
  });

  test('«+15 мин» переносит уведомление и пишет в ленту', () async {
    final seeded = await seed();
    await service.materializeDue(now: DateTime(2026, 12, 14, 19));
    await service.materializeDue(now: DateTime(2026, 12, 14, 20, 1));

    final messages = DriftChatRepository(db, scheduler);
    await service.applyAction(
      ReminderAction.snooze,
      eventId: seeded.eventId,
      now: DateTime(2026, 12, 14, 20, 5),
    );

    expect(scheduler.snoozes, hasLength(1));
    expect(scheduler.snoozes.single.eventId, seeded.eventId);
    expect(scheduler.snoozes.single.at, DateTime(2026, 12, 14, 20, 20));

    final items = await messages.watchMessages(seeded.chatId).first;
    expect(items[0].action, ReminderAction.snooze);
    expect(items[1].text, 'Перенесено: напомню в 20:20');
  });

  test('«Пропустить» отмечает напоминание и пишет в ленту', () async {
    final seeded = await seed();
    await service.materializeDue(now: DateTime(2026, 12, 14, 19));
    await service.materializeDue(now: DateTime(2026, 12, 14, 20, 1));

    final messages = DriftChatRepository(db, scheduler);
    await service.applyAction(
      ReminderAction.skip,
      eventId: seeded.eventId,
      now: DateTime(2026, 12, 14, 20, 6),
    );

    final items = await messages.watchMessages(seeded.chatId).first;
    expect(items[0].action, ReminderAction.skip);
    expect(items[1].text, 'Пропущено: Читать 20 страниц');
    expect(scheduler.snoozes, isEmpty);
  });

  test(
    'действие до появления карточки помечает сработавшее напоминание',
    () async {
      final seeded = await seed();
      final messages = DriftChatRepository(db, scheduler);
      await service.applyAction(
        ReminderAction.done,
        eventId: seeded.eventId,
        now: DateTime(2026, 12, 14, 20, 14),
      );
      final items = await messages.watchMessages(seeded.chatId).first;
      expect(items, hasLength(2));
      expect(items[0].kind, MessageKind.reminder);
      expect(items[0].action, ReminderAction.done);
      expect(items[0].createdAt, DateTime(2026, 12, 14, 20));
      expect(items[1].text, '✅ Отмечено в 20:14');
    },
  );

  test(
    'действие без сработавшего напоминания пишет только подтверждение',
    () async {
      final seeded = await seed();
      final messages = DriftChatRepository(db, scheduler);
      await service.applyAction(
        ReminderAction.done,
        eventId: seeded.eventId,
        now: DateTime(2026, 12, 14, 10),
      );
      final items = await messages.watchMessages(seeded.chatId).first;
      expect(items, hasLength(1));
      expect(items.single.text, '✅ Отмечено в 10:00');
    },
  );

  test('разовое событие срабатывает один раз', () async {
    await seed(oneOffDate: DateTime(2026, 12, 20), weekdaysMask: 0);
    await service.materializeDue(now: DateTime(2026, 12, 14, 19));
    expect(await service.materializeDue(now: DateTime(2026, 12, 20, 20, 1)), 1);
    expect(await service.materializeDue(now: DateTime(2026, 12, 22, 20, 1)), 0);
    final rows = await db.select(db.messages).get();
    expect(rows, hasLength(1));
    expect(rows.single.createdAt, DateTime(2026, 12, 20, 20));
  });

  test('id действия уведомления кодируется и разбирается', () {
    final id = ReminderAction.encodeActionId(ReminderAction.snooze, 'evt-1');
    expect(id, 'snooze:evt-1');
    final parsed = ReminderAction.parseActionId(id);
    expect(parsed?.action, ReminderAction.snooze);
    expect(parsed?.eventId, 'evt-1');
    expect(ReminderAction.parseActionId(null), isNull);
    expect(ReminderAction.parseActionId(''), isNull);
    expect(ReminderAction.parseActionId('unknown:evt-1'), isNull);
    expect(ReminderAction.parseActionId('done:'), isNull);
  });
}
