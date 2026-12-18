import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hime/core/data/drift_chat_repository.dart';
import 'package:hime/core/data/drift_data_repository.dart';
import 'package:hime/core/data/drift_repetition_repository.dart';
import 'package:hime/core/database/app_database.dart';
import 'package:hime/core/models/chat_mode.dart';
import 'package:hime/core/models/data_item.dart';
import 'package:hime/core/models/repetition.dart';

import 'fakes.dart';

void main() {
  late AppDatabase db;
  late DriftDataRepository data;
  late DriftRepetitionRepository repeats;

  setUp(() {
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    data = DriftDataRepository(db);
    repeats = DriftRepetitionRepository(db, data);
  });

  tearDown(() => db.close());

  test(
    'контейнер парсит пары, хранится как объект Данных и считает статистику',
    () async {
      final id = await repeats.createContainer(
        title: 'Английский',
        content: 'hello — привет\ncat — кот\nбез пары\nhello — привет',
        dailyLimit: 10,
      );

      final item = await data.getById(id);
      expect(item, isNotNull);
      expect(item!.type, DataType.card);
      expect(item.title, 'Английский');

      final container = await repeats.getContainer(id);
      expect(container, isNotNull);
      expect(container!.scheduling, RepetitionScheduling.srs);
      expect(container.dailyLimit, 10);

      final items = await repeats.watchItems(id).first;
      expect(items.map((e) => e.front), ['hello', 'cat']);
      expect(items.map((e) => e.back), ['привет', 'кот']);

      final stats = await repeats.getStats(id);
      expect(stats.total, 2);
      expect(stats.due, 2);
      expect(stats.fresh, 2);
      expect(stats.learned, 0);
    },
  );

  test('SRS-оценки растут и сбрасываются', () async {
    final id = await repeats.createContainer(
      title: 'Слова',
      content: 'a — b',
      dailyLimit: 5,
    );
    final item = (await repeats.watchItems(id).first).single;
    final start = DateTime(2026, 1, 1, 12);

    final first = await repeats.review(item.id, RepeatRating.good, now: start);
    expect(first.intervalDays, 1);
    expect(first.state, RepeatState.learning);
    expect(first.reps, 1);
    expect(first.dueAt, start.add(const Duration(days: 1)));
    expect(
      await repeats.dueItems(id, now: start.add(const Duration(hours: 1))),
      isEmpty,
    );

    final second = await repeats.review(
      item.id,
      RepeatRating.good,
      now: start.add(const Duration(days: 1)),
    );
    expect(second.intervalDays, 3);
    expect(second.state, RepeatState.review);
    expect(second.reps, 2);

    final again = await repeats.review(
      item.id,
      RepeatRating.again,
      now: start.add(const Duration(days: 4)),
    );
    expect(again.intervalDays, 0);
    expect(again.state, RepeatState.learning);
    expect(again.reps, 0);
    expect(again.lapses, 1);
    expect(again.ease, closeTo(2.3, 0.0001));
    expect(again.dueAt, start.add(const Duration(days: 4, minutes: 10)));
  });

  test('ручной интервал ставит следующую дату по настройке', () async {
    final id = await repeats.createContainer(
      title: 'Ручной',
      content: 'q — a',
      scheduling: RepetitionScheduling.manual,
      manualIntervalDays: 3,
    );
    final item = (await repeats.watchItems(id).first).single;
    final start = DateTime(2026, 2, 1, 9);

    final first = await repeats.review(item.id, RepeatRating.good, now: start);
    expect(first.intervalDays, 3);
    expect(first.dueAt, start.add(const Duration(days: 3)));
    expect(first.state, RepeatState.review);

    await repeats.updateSettings(
      dataItemId: id,
      scheduling: RepetitionScheduling.manual,
      manualIntervalDays: 5,
      dailyLimit: 7,
    );
    final updated = await repeats.getContainer(id);
    expect(updated!.manualIntervalDays, 5);
    expect(updated.dailyLimit, 7);

    final second = await repeats.review(
      item.id,
      RepeatRating.good,
      now: start.add(const Duration(days: 3)),
    );
    expect(second.intervalDays, 5);
    expect(second.dueAt, start.add(const Duration(days: 8)));
  });

  test('addPairs пропускает дубли и дописывает содержимое объекта', () async {
    final id = await repeats.createContainer(title: 'Колода', content: 'a — b');
    final added = await repeats.addPairs(id, [
      ('a', 'b'),
      ('c', 'd'),
      ('C', 'D'),
    ]);
    expect(added, 1);

    final items = await repeats.watchItems(id).first;
    expect(items, hasLength(2));
    final item = await data.getById(id);
    expect(item!.content, contains('a — b'));
    expect(item.content, contains('c — d'));
  });

  test(
    'ensureContainer превращает существующую карточку в контейнер',
    () async {
      final dataId = await data.add(
        type: DataType.card,
        title: 'Deck',
        content: 'one — two\nthree — four',
      );
      expect(await repeats.ensureContainer(dataId), 2);
      expect(await repeats.ensureContainer(dataId), 2);
      expect(await repeats.watchItems(dataId).first, hasLength(2));
    },
  );

  test('контейнер привязывается к чату и сбрасывает прогресс', () async {
    final chats = DriftChatRepository(db, FakeScheduler());
    final chatId = await chats.createChat(
      title: 'Английский',
      mode: ChatMode.repetition,
    );
    final id = await repeats.createContainer(
      title: 'Английский',
      content: 'q — a',
    );
    final item = await data.getById(id);
    await data.attachToChat(chatId: chatId, item: item!);

    expect((await repeats.getContainerForChat(chatId))!.dataItemId, id);
    expect((await repeats.watchContainerForChat(chatId).first)!.dataItemId, id);

    final card = (await repeats.watchItems(id).first).single;
    await repeats.review(card.id, RepeatRating.good);
    expect((await repeats.getStats(id)).due, 0);

    await repeats.resetProgress(id);
    final stats = await repeats.getStats(id);
    expect(stats.due, 1);
    expect(stats.fresh, 1);
    expect(await db.select(db.reviewLogs).get(), isEmpty);
  });
}
