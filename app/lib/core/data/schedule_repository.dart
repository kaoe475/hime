import '../models/schedule_event.dart';
import '../notifications/reminder_scheduler.dart';

abstract interface class ScheduleRepository {
  Stream<List<ScheduleEvent>> watchForChat(String chatId);

  Future<ScheduleEvent> add({
    required String chatId,
    required String action,
    required int timeMinutes,
    required int weekdaysMask,
    required String notificationTitle,
    required String notificationBody,
    required NotificationActionLabels notificationActions,
    DateTime? oneOffDate,
  });

  Future<void> delete(String eventId);

  Future<List<ScheduleEvent>> allEnabled();
}
