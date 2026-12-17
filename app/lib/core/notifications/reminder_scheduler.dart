import '../models/schedule_event.dart';

/// Подписи кнопок действия в уведомлении-напоминании.
class NotificationActionLabels {
  const NotificationActionLabels({
    required this.done,
    required this.snooze,
    required this.skip,
  });

  final String done;
  final String snooze;
  final String skip;
}

/// Абстракция планировщика напоминаний: репозиторий не знает, чем именно
/// планируются уведомления. В тестах можно подменить.
abstract interface class ReminderScheduler {
  Future<void> initialize();

  Future<void> requestPermissions();

  Future<bool> canScheduleExact();

  Future<bool> notificationsEnabled();

  Future<void> schedule(
    ScheduleEvent event, {
    required String title,
    required String body,
    required NotificationActionLabels actions,
  });

  /// Разовое напоминание «+15 минут» после нажатия «Перенести».
  Future<void> scheduleSnooze(
    ScheduleEvent event, {
    required DateTime at,
    required String title,
    required String body,
    required NotificationActionLabels actions,
  });

  Future<void> cancel(ScheduleEvent event);
}
