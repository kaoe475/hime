import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hime/core/data/drift_chat_repository.dart';
import 'package:hime/core/data/drift_data_repository.dart';
import 'package:hime/core/data/drift_repetition_repository.dart';
import 'package:hime/core/data/drift_schedule_repository.dart';
import 'package:hime/core/database/app_database.dart';
import 'package:hime/core/i18n/app_strings.dart';
import 'package:hime/core/models/app_settings.dart';
import 'package:hime/core/models/chat_mode.dart';
import 'package:hime/core/models/data_item.dart';
import 'package:hime/core/models/repetition.dart';
import 'package:hime/core/notifications/reminder_scheduler.dart';
import 'package:hime/core/services/attachment_store.dart';
import 'package:hime/core/services/backup_service.dart';
import 'package:path/path.dart' as p;

import 'fakes.dart';

void main() {
  const actions = NotificationActionLabels(
    done: 'Готово',
    snooze: '+15',
    skip: 'Пропустить',
  );
  late AppDatabase db;
  late FakeScheduler scheduler;
  late MemorySettingsRepository settings;
  late Directory tempDir;
  late AttachmentStore attachments;

  setUp(() async {
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    scheduler = FakeScheduler();
    settings = MemorySettingsRepository();
    tempDir = await Directory.systemTemp.createTemp('hime_backup_test_');
    attachments = AttachmentStore(
      baseDirectory: () async => Directory(p.join(tempDir.path, 'attachments')),
    );
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  BackupService service() => BackupService(
    db: db,
    scheduler: scheduler,
    settingsRepository: settings,
    attachments: attachments,
    strings: AppStrings('ru'),
  );

  test(
    'экспорт и восстановление архива возвращают данные и вложения',
    () async {
      final chats = DriftChatRepository(db, scheduler);
      final schedules = DriftScheduleRepository(db, scheduler);
      final data = DriftDataRepository(db);

      final chatId = await chats.createChat(
        title: 'Учёба',
        mode: ChatMode.schedule,
        description: 'описание',
      );
      await chats.addMessage(chatId: chatId, text: 'важное сообщение');
      await schedules.add(
        chatId: chatId,
        action: 'Читать',
        timeMinutes: 9 * 60,
        weekdaysMask: 31,
        notificationTitle: 'Пора читать',
        notificationBody: 'Открой чат',
        notificationActions: actions,
      );
      final noteId = await data.add(
        type: DataType.note,
        title: 'Заметка',
        content: 'текст',
        tags: [' Учёба ', '#важное', 'учёба'],
      );
      final note = (await data.getById(noteId))!;
      expect(note.tags, ['важное', 'учёба']);
      await data.attachToChat(chatId: chatId, item: note);
      final filePath = await attachments.importBytes([
        1,
        2,
        3,
        4,
        5,
      ], fileName: 'конспект.pdf');
      await data.add(
        type: DataType.file,
        title: 'Конспект',
        filePath: filePath,
      );
      settings.settings = const AppSettings(
        theme: ThemePreference.dark,
        languageCode: 'en',
        dataView: DataViewMode.grid,
      );

      final backup = await service().exportArchive();

      // Имитируем потерю всех данных.
      await db.delete(db.messages).go();
      await db.delete(db.scheduleEvents).go();
      await db.delete(db.chats).go();
      await db.delete(db.dataItems).go();
      await attachments.delete(filePath);
      settings.settings = const AppSettings();
      scheduler.scheduled.clear();

      await service().restoreArchive(backup);

      final restoredChats = await db.select(db.chats).get();
      expect(restoredChats, hasLength(1));
      expect(restoredChats.single.title, 'Учёба');
      expect(restoredChats.single.description, 'описание');

      final messages = await db.select(db.messages).get();
      expect(
        messages.map((m) => m.body),
        containsAll(['важное сообщение', 'Заметка']),
      );
      expect(messages.where((m) => m.kind == 'card').single.refId, noteId);

      final links = await db.select(db.chatDataLinks).get();
      expect(links, hasLength(1));
      expect(links.single.chatId, chatId);
      expect(links.single.dataItemId, noteId);

      final restoredNote = (await DriftDataRepository(db).getById(noteId))!;
      expect(restoredNote.tags, ['важное', 'учёба']);

      final events = await db.select(db.scheduleEvents).get();
      expect(events, hasLength(1));
      expect(events.single.action, 'Читать');
      expect(scheduler.scheduled, [events.single.id]);

      final items = await db.select(db.dataItems).get();
      expect(items, hasLength(2));
      expect(await db.select(db.tags).get(), hasLength(2));
      final restoredFile = items.firstWhere((item) => item.type == 'file');
      expect(restoredFile.filePath, isNotNull);
      expect(restoredFile.filePath, isNot(filePath));
      expect(await File(restoredFile.filePath!).readAsBytes(), [1, 2, 3, 4, 5]);

      expect(settings.settings.theme, ThemePreference.dark);
      expect(settings.settings.languageCode, 'en');
      expect(settings.settings.dataView, DataViewMode.grid);
    },
  );

  test(
    'восстановление заменяет текущие данные и снимает старые будильники',
    () async {
      final schedules = DriftScheduleRepository(db, scheduler);
      final chatId = await DriftChatRepository(
        db,
        scheduler,
      ).createChat(title: 'Старый', mode: ChatMode.schedule);
      final oldEvent = await schedules.add(
        chatId: chatId,
        action: 'Старое',
        timeMinutes: 600,
        weekdaysMask: 1,
        notificationTitle: 't',
        notificationBody: 'b',
        notificationActions: actions,
      );
      final backup = await service().exportArchive();

      final extraId = await DriftChatRepository(
        db,
        scheduler,
      ).createChat(title: 'Лишний', mode: ChatMode.schedule);
      final extraEvent = await schedules.add(
        chatId: extraId,
        action: 'Лишнее',
        timeMinutes: 700,
        weekdaysMask: 1,
        notificationTitle: 't',
        notificationBody: 'b',
        notificationActions: actions,
      );
      scheduler.cancelled.clear();
      scheduler.scheduled.clear();

      await service().restoreArchive(backup);

      expect(scheduler.cancelled, contains(extraEvent.id));
      expect(scheduler.cancelled, contains(oldEvent.id));
      final chats = await db.select(db.chats).get();
      expect(chats.map((c) => c.title), ['Старый']);
    },
  );

  test('архив сохраняет контейнер повторения, карточки и прогресс', () async {
    final chats = DriftChatRepository(db, scheduler);
    final data = DriftDataRepository(db);
    final repeats = DriftRepetitionRepository(db, data);
    final chatId = await chats.createChat(
      title: 'Слова',
      mode: ChatMode.repetition,
    );
    final containerId = await repeats.createContainer(
      title: 'Слова',
      content: 'hello — привет\ncat — кот',
      scheduling: RepetitionScheduling.manual,
      manualIntervalDays: 4,
      dailyLimit: 12,
    );
    final container = await data.getById(containerId);
    await data.attachToChat(chatId: chatId, item: container!);
    final item = (await repeats.watchItems(containerId).first).first;
    await repeats.review(item.id, RepeatRating.good);

    final backup = await service().exportArchive();
    await db.delete(db.reviewLogs).go();
    await db.delete(db.repeatItems).go();
    await db.delete(db.repetitionContainers).go();
    await db.delete(db.chatDataLinks).go();
    await db.delete(db.dataItems).go();
    await db.delete(db.chats).go();

    await service().restoreArchive(backup);

    final restored = await repeats.getContainer(containerId);
    expect(restored, isNotNull);
    expect(restored!.scheduling, RepetitionScheduling.manual);
    expect(restored.manualIntervalDays, 4);
    expect(restored.dailyLimit, 12);
    expect(await repeats.watchItems(containerId).first, hasLength(2));
    expect(await db.select(db.reviewLogs).get(), hasLength(1));
    expect(
      (await repeats.getContainerForChat(chatId))!.dataItemId,
      containerId,
    );
  });

  test('неподходящий файл даёт FormatException и не трогает данные', () async {
    final chatId = await DriftChatRepository(
      db,
      scheduler,
    ).createChat(title: 'Остаться', mode: ChatMode.repetition);
    expect(
      () => service().restoreArchive(Uint8List.fromList([1, 2, 3])),
      throwsFormatException,
    );
    expect(
      await db.select(db.chats).getSingle(),
      isA<ChatRow>().having((c) => c.id, 'id', chatId),
    );
  });
}
