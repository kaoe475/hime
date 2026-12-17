import 'package:hime/core/data/settings_repository.dart';
import 'package:hime/core/models/app_settings.dart';
import 'package:hime/core/models/schedule_event.dart';
import 'package:hime/core/notifications/reminder_scheduler.dart';

class FakeScheduler implements ReminderScheduler {
  final scheduled = <String>[];
  final cancelled = <String>[];
  final snoozes = <({String eventId, DateTime at})>[];

  @override
  Future<void> initialize() async {}

  @override
  Future<void> requestPermissions() async {}

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> notificationsEnabled() async => true;

  @override
  Future<void> schedule(
    ScheduleEvent event, {
    required String title,
    required String body,
    required NotificationActionLabels actions,
  }) async {
    scheduled.add(event.id);
  }

  @override
  Future<void> scheduleSnooze(
    ScheduleEvent event, {
    required DateTime at,
    required String title,
    required String body,
    required NotificationActionLabels actions,
  }) async {
    snoozes.add((eventId: event.id, at: at));
  }

  @override
  Future<void> cancel(ScheduleEvent event) async {
    cancelled.add(event.id);
  }
}

class MemorySettingsRepository implements SettingsRepository {
  AppSettings settings = const AppSettings();
  DateTime? reminderCursor;

  @override
  Future<AppSettings> load() async => settings;

  @override
  Future<void> save(AppSettings value) async {
    settings = value;
  }

  @override
  Future<DateTime?> loadReminderCursor() async => reminderCursor;

  @override
  Future<void> saveReminderCursor(DateTime cursor) async {
    reminderCursor = cursor;
  }
}
