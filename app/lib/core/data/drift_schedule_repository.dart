import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../models/schedule_event.dart';
import '../notifications/reminder_scheduler.dart';
import 'mappers.dart';
import 'schedule_repository.dart';

class DriftScheduleRepository implements ScheduleRepository {
  DriftScheduleRepository(this._db, this._scheduler);

  final AppDatabase _db;
  final ReminderScheduler _scheduler;
  final _uuid = const Uuid();

  @override
  Stream<List<ScheduleEvent>> watchForChat(String chatId) {
    final query = _db.select(_db.scheduleEvents)
      ..where((t) => t.chatId.equals(chatId))
      ..orderBy([(t) => OrderingTerm.asc(t.timeMinutes)]);
    return query.watch().map((rows) => rows.map((r) => r.toDomain()).toList());
  }

  @override
  Future<ScheduleEvent> add({
    required String chatId,
    required String action,
    required int timeMinutes,
    required int weekdaysMask,
    required String notificationTitle,
    required String notificationBody,
    required NotificationActionLabels notificationActions,
    DateTime? oneOffDate,
  }) async {
    final event = ScheduleEvent(
      id: _uuid.v4(),
      chatId: chatId,
      action: action.trim(),
      timeMinutes: timeMinutes,
      weekdaysMask: weekdaysMask,
      oneOffDate: oneOffDate,
      enabled: true,
      createdAt: DateTime.now(),
    );
    await _db
        .into(_db.scheduleEvents)
        .insert(
          ScheduleEventsCompanion.insert(
            id: event.id,
            chatId: event.chatId,
            action: event.action,
            timeMinutes: event.timeMinutes,
            weekdaysMask: event.weekdaysMask,
            createdAt: event.createdAt,
            oneOffDate: Value(oneOffDate),
          ),
        );
    await _scheduler.schedule(
      event,
      title: notificationTitle,
      body: notificationBody,
      actions: notificationActions,
    );
    return event;
  }

  @override
  Future<void> delete(String eventId) async {
    final query = _db.select(_db.scheduleEvents)
      ..where((t) => t.id.equals(eventId));
    final row = await query.getSingleOrNull();
    if (row != null) {
      await _scheduler.cancel(row.toDomain());
    }
    await (_db.delete(
      _db.scheduleEvents,
    )..where((t) => t.id.equals(eventId))).go();
  }

  @override
  Future<List<ScheduleEvent>> allEnabled() async {
    final query = _db.select(_db.scheduleEvents)
      ..where((t) => t.enabled.equals(true));
    return (await query.get()).map((r) => r.toDomain()).toList();
  }
}
