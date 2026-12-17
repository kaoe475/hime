import 'package:flutter_test/flutter_test.dart';
import 'package:hime/core/models/chat_mode.dart';
import 'package:hime/core/models/schedule_event.dart';
import 'package:hime/core/models/schedule_time.dart';

void main() {
  group('ScheduleTime.parseTime', () {
    test('разбирает корректное время', () {
      expect(ScheduleTime.parseTime('20:00'), 20 * 60);
      expect(ScheduleTime.parseTime('09:05'), 9 * 60 + 5);
      expect(ScheduleTime.parseTime(' 7:30 '), 7 * 60 + 30);
    });

    test('отклоняет некорректное время', () {
      expect(ScheduleTime.parseTime('24:00'), isNull);
      expect(ScheduleTime.parseTime('20:60'), isNull);
      expect(ScheduleTime.parseTime('20'), isNull);
      expect(ScheduleTime.parseTime('abc'), isNull);
      expect(ScheduleTime.parseTime('-1:00'), isNull);
    });

    test('форматирует обратно', () {
      expect(ScheduleTime.formatTime(20 * 60), '20:00');
      expect(ScheduleTime.formatTime(9 * 60 + 5), '09:05');
    });
  });

  group('маска дней недели', () {
    test('понедельник — младший бит', () {
      expect(ScheduleTime.bitFor(1), 1);
      expect(ScheduleTime.bitFor(7), 64);
      expect(ScheduleTime.weekdayMask([1, 3, 5]), 1 + 4 + 16);
    });

    test('включённые дни читаются обратно', () {
      final mask = ScheduleTime.weekdayMask([2, 6]);
      expect(ScheduleTime.isEnabled(mask, 2), isTrue);
      expect(ScheduleTime.isEnabled(mask, 6), isTrue);
      expect(ScheduleTime.isEnabled(mask, 1), isFalse);
      expect(ScheduleTime.weekdaysOf(mask), [2, 6]);
    });
  });

  group('nextTrigger', () {
    ScheduleEvent event({
      int timeMinutes = 20 * 60,
      int mask = 127,
      DateTime? oneOff,
      bool enabled = true,
    }) => ScheduleEvent(
      id: 'e1',
      chatId: 'c1',
      action: 'Читать',
      timeMinutes: timeMinutes,
      weekdaysMask: mask,
      oneOffDate: oneOff,
      enabled: enabled,
      createdAt: DateTime(2026, 1, 1),
    );

    test('сегодняшнее время впереди — сегодня', () {
      final now = DateTime(2026, 12, 12, 10, 0); // суббота
      final next = ScheduleTime.nextTrigger(event(), now);
      expect(next, DateTime(2026, 12, 12, 20, 0));
    });

    test('прошедшее время — следующий подходящий день', () {
      final now = DateTime(2026, 12, 12, 21, 0); // суббота, 21:00
      final next = ScheduleTime.nextTrigger(
        event(mask: ScheduleTime.weekdayMask([1])),
        now,
      );
      expect(next, DateTime(2026, 12, 14, 20, 0)); // понедельник
    });

    test('выключенное событие не срабатывает', () {
      final now = DateTime(2026, 12, 12, 10, 0);
      expect(ScheduleTime.nextTrigger(event(enabled: false), now), isNull);
    });

    test('разовое событие в прошлом не срабатывает', () {
      final now = DateTime(2026, 12, 12, 10, 0);
      expect(
        ScheduleTime.nextTrigger(event(oneOff: DateTime(2026, 12, 11)), now),
        isNull,
      );
    });

    test('разовое событие в будущем срабатывает один раз', () {
      final now = DateTime(2026, 12, 12, 10, 0);
      final next = ScheduleTime.nextTrigger(
        event(oneOff: DateTime(2026, 12, 20)),
        now,
      );
      expect(next, DateTime(2026, 12, 20, 20, 0));
    });
  });

  group('ChatMode', () {
    test('читается из сохранённого id', () {
      expect(ChatMode.fromId('schedule'), ChatMode.schedule);
      expect(ChatMode.fromId('triage'), ChatMode.triage);
    });

    test('неизвестный id безопасно падает в расписание', () {
      expect(ChatMode.fromId('unknown'), ChatMode.schedule);
    });
  });

  group('occurrencesBetween', () {
    ScheduleEvent event({
      int mask = 127,
      DateTime? oneOff,
      int minutes = 20 * 60,
    }) => ScheduleEvent(
      id: 'e',
      chatId: 'c',
      action: 'Читать',
      timeMinutes: minutes,
      weekdaysMask: mask,
      oneOffDate: oneOff,
      enabled: true,
      createdAt: DateTime(2026, 1, 1),
    );

    test('находит срабатывания в интервале (after, until]', () {
      final result = ScheduleTime.occurrencesBetween(
        event(),
        DateTime(2026, 12, 14, 19),
        DateTime(2026, 12, 16, 20),
      );
      expect(result, [
        DateTime(2026, 12, 14, 20),
        DateTime(2026, 12, 15, 20),
        DateTime(2026, 12, 16, 20),
      ]);
    });

    test('учитывает только выбранные дни и лимит', () {
      // 2026-12-14 — понедельник; маска только на понедельник.
      final mondayOnly = event(mask: ScheduleTime.bitFor(1));
      expect(
        ScheduleTime.occurrencesBetween(
          mondayOnly,
          DateTime(2026, 12, 13),
          DateTime(2026, 12, 29),
        ),
        [
          DateTime(2026, 12, 14, 20),
          DateTime(2026, 12, 21, 20),
          DateTime(2026, 12, 28, 20),
        ],
      );
      expect(
        ScheduleTime.occurrencesBetween(
          event(),
          DateTime(2026, 12, 13),
          DateTime(2027, 1, 13),
          limit: 5,
        ),
        hasLength(5),
      );
    });

    test('разовое событие попадает в интервал только один раз', () {
      final oneOff = event(mask: 0, oneOff: DateTime(2026, 12, 20));
      expect(
        ScheduleTime.occurrencesBetween(
          oneOff,
          DateTime(2026, 12, 19),
          DateTime(2026, 12, 21),
        ),
        [DateTime(2026, 12, 20, 20)],
      );
      expect(
        ScheduleTime.occurrencesBetween(
          oneOff,
          DateTime(2026, 12, 20, 20),
          DateTime(2026, 12, 25),
        ),
        isEmpty,
      );
    });
  });
}
