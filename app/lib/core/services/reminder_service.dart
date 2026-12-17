import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../data/mappers.dart';
import '../data/settings_repository.dart';
import '../database/app_database.dart';
import '../i18n/app_strings.dart';
import '../models/message.dart';
import '../models/reminder_action.dart';
import '../models/schedule_event.dart';
import '../models/schedule_time.dart';
import '../notifications/reminder_scheduler.dart';

/// Связывает расписание, ленту чата и уведомления:
/// - переносит сработавшие события в ленту как сообщения-напоминания;
/// - применяет решения пользователя («Сделано», «+15 мин», «Пропустить»).
class ReminderService {
  ReminderService({
    required this.db,
    required this.scheduler,
    required SettingsRepository settingsRepository,
    required this.strings,
  }) : _settings = settingsRepository;

  final AppDatabase db;
  final ReminderScheduler scheduler;
  final SettingsRepository _settings;
  final AppStrings strings;
  final _uuid = const Uuid();

  static const maxLookback = Duration(days: 14);
  static const maxOccurrencesPerEvent = 30;

  static String reminderMessageId(String eventId, DateTime occurrence) =>
      'rem:$eventId:${occurrence.millisecondsSinceEpoch}';

  /// Создаёт сообщения-напоминания для событий, сработавших после курсора
  /// (включительно по `now`). Повторный вызов безопасен: id детерминированы.
  Future<int> materializeDue({DateTime? now}) async {
    final at = now ?? DateTime.now();
    final storedCursor = await _settings.loadReminderCursor();
    if (storedCursor == null) {
      // Первый запуск: не засыпаем историей, просто начинаем отсчёт.
      await _settings.saveReminderCursor(at);
      return 0;
    }

    var start = storedCursor;
    final earliest = at.subtract(maxLookback);
    if (start.isBefore(earliest)) start = earliest;
    if (!at.isAfter(start)) return 0;

    final rows = await (db.select(
      db.scheduleEvents,
    )..where((t) => t.enabled.equals(true))).get();
    final events = rows.map((r) => r.toDomain()).toList();

    var inserted = 0;
    await db.transaction(() async {
      for (final event in events) {
        final occurrences = ScheduleTime.occurrencesBetween(
          event,
          start,
          at,
          limit: maxOccurrencesPerEvent,
        );
        for (final occurrence in occurrences) {
          final id = reminderMessageId(event.id, occurrence);
          final existing = await (db.select(
            db.messages,
          )..where((t) => t.id.equals(id))).getSingleOrNull();
          if (existing != null) continue;

          await db
              .into(db.messages)
              .insert(
                MessagesCompanion.insert(
                  id: id,
                  chatId: event.chatId,
                  role: MessageRole.bot.name,
                  kind: MessageKind.reminder.name,
                  body: event.action,
                  createdAt: occurrence,
                  refId: Value(event.id),
                ),
              );
          inserted++;
        }
      }
    });
    await _settings.saveReminderCursor(at);
    return inserted;
  }

  /// Применяет действие к событию и пишет подтверждение в ленту.
  Future<void> applyAction(
    ReminderAction action, {
    required String eventId,
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final eventRow = await (db.select(
      db.scheduleEvents,
    )..where((t) => t.id.equals(eventId))).getSingleOrNull();
    if (eventRow == null) return;
    final event = eventRow.toDomain();

    final chat = await (db.select(
      db.chats,
    )..where((t) => t.id.equals(event.chatId))).getSingleOrNull();
    if (chat == null) return;

    final snoozeUntil = at.add(const Duration(minutes: 15));

    await db.transaction(() async {
      final pending =
          await (db.select(db.messages)
                ..where(
                  (t) =>
                      t.refId.equals(eventId) &
                      t.kind.equals(MessageKind.reminder.name) &
                      t.action.isNull(),
                )
                ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
                ..limit(1))
              .getSingleOrNull();
      if (pending != null) {
        await (db.update(db.messages)..where((t) => t.id.equals(pending.id)))
            .write(MessagesCompanion(action: Value(action.id)));
      } else {
        // Действие могло прийти из уведомления до того, как materializeDue
        // успел создать карточку (например, при холодном старте).
        final occurrence = _latestOccurrence(event, at);
        if (occurrence != null) {
          final id = reminderMessageId(eventId, occurrence);
          final existing = await (db.select(
            db.messages,
          )..where((t) => t.id.equals(id))).getSingleOrNull();
          if (existing == null) {
            await db
                .into(db.messages)
                .insert(
                  MessagesCompanion.insert(
                    id: id,
                    chatId: event.chatId,
                    role: MessageRole.bot.name,
                    kind: MessageKind.reminder.name,
                    body: event.action,
                    createdAt: occurrence,
                    refId: Value(event.id),
                    action: Value(action.id),
                  ),
                );
          } else if (existing.action == null) {
            await (db.update(db.messages)..where((t) => t.id.equals(id))).write(
              MessagesCompanion(action: Value(action.id)),
            );
          }
        }
      }

      final confirmation = switch (action) {
        ReminderAction.done => strings.reminderDoneAt(_formatTime(at)),
        ReminderAction.snooze => strings.reminderSnoozedTo(
          _formatTime(snoozeUntil),
        ),
        ReminderAction.skip => strings.reminderSkipped(event.action),
      };
      await _insertBotMessage(event.chatId, confirmation, at);
    });

    if (action == ReminderAction.snooze) {
      try {
        await scheduler.scheduleSnooze(
          event,
          at: snoozeUntil,
          title: strings.notificationTitle(event.action),
          body: strings.notificationBody,
          actions: strings.notificationActions,
        );
      } catch (_) {
        // Подтверждение уже записано; если будильник не поставился,
        // пользователь всё равно увидит перенос в ленте.
      }
    }
  }

  /// Окно, в котором действие из уведомления привязывается к сработавшему
  /// событию. Нужно, чтобы «Сделано» утром не отметило вчерашнее напоминание
  /// другого дня, если карточка ещё не создана.
  static const actionMatchWindow = Duration(hours: 12);

  static DateTime? _latestOccurrence(ScheduleEvent event, DateTime until) {
    final occurrences = ScheduleTime.occurrencesBetween(
      event,
      until.subtract(actionMatchWindow),
      until,
      limit: maxOccurrencesPerEvent,
    );
    return occurrences.isEmpty ? null : occurrences.last;
  }

  Future<void> _insertBotMessage(
    String chatId,
    String text,
    DateTime at,
  ) async {
    await db
        .into(db.messages)
        .insert(
          MessagesCompanion.insert(
            id: _uuid.v4(),
            chatId: chatId,
            role: MessageRole.bot.name,
            kind: MessageKind.text.name,
            body: text,
            createdAt: at,
          ),
        );
  }

  static String _formatTime(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}
