import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminder_action.dart';
import '../models/schedule_event.dart';
import '../models/schedule_time.dart';
import 'reminder_scheduler.dart';

class LocalNotificationScheduler implements ReminderScheduler {
  LocalNotificationScheduler({
    FlutterLocalNotificationsPlugin? plugin,
    this.onNotificationTap,
    this.onNotificationAction,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Вызывается при нажатии на уведомление. Payload — id чата.
  final void Function(String? payload)? onNotificationTap;

  /// Вызывается при нажатии на кнопку действия в уведомлении.
  final void Function(ReminderAction action, String eventId)?
  onNotificationAction;

  bool _initialized = false;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
    } catch (_) {
      // Если платформа не отдала зону, остаёмся в UTC — приложение продолжит работать.
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
    );
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _handleResponse,
    );
    _initialized = true;
  }

  void _handleResponse(NotificationResponse response) {
    final parsed = ReminderAction.parseActionId(response.actionId);
    if (parsed != null) {
      onNotificationAction?.call(parsed.action, parsed.eventId);
      return;
    }
    onNotificationTap?.call(response.payload);
  }

  /// Ответ уведомления, с которого запустилось приложение (если было).
  Future<NotificationResponse?> launchResponse() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return details?.notificationResponse;
  }

  @override
  Future<void> requestPermissions() async {
    await _android?.requestNotificationsPermission();
    await _android?.requestExactAlarmsPermission();
  }

  @override
  Future<bool> canScheduleExact() async =>
      await _android?.canScheduleExactNotifications() ?? false;

  @override
  Future<bool> notificationsEnabled() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<void> schedule(
    ScheduleEvent event, {
    required String title,
    required String body,
    required NotificationActionLabels actions,
  }) async {
    await initialize();
    await cancel(event);

    final now = tz.TZDateTime.now(tz.local);
    final oneOff = event.oneOffDate;
    if (oneOff != null) {
      final at = ScheduleTime.nextTrigger(event, now);
      if (at == null) return;
      await _scheduleOne(
        id: _baseId(event.id),
        eventId: event.id,
        payload: event.chatId,
        at: tz.TZDateTime.from(at, tz.local),
        title: title,
        body: body,
        actions: actions,
      );
      return;
    }

    for (var day = 1; day <= 7; day++) {
      if (!ScheduleTime.isEnabled(event.weekdaysMask, day)) continue;
      final at = ScheduleTime.nextForWeekday(event, now, day);
      if (at == null) continue;
      await _plugin.zonedSchedule(
        id: _idForDay(event.id, day),
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        notificationDetails: _details(actions, event.id),
        androidScheduleMode: await _scheduleMode(),
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: event.chatId,
      );
    }
  }

  @override
  Future<void> scheduleSnooze(
    ScheduleEvent event, {
    required DateTime at,
    required String title,
    required String body,
    required NotificationActionLabels actions,
  }) async {
    await initialize();
    await _plugin.cancel(id: _snoozeId(event.id));
    await _scheduleOne(
      id: _snoozeId(event.id),
      eventId: event.id,
      payload: event.chatId,
      at: tz.TZDateTime.from(at, tz.local),
      title: title,
      body: body,
      actions: actions,
    );
  }

  Future<void> _scheduleOne({
    required int id,
    required String eventId,
    required String payload,
    required tz.TZDateTime at,
    required String title,
    required String body,
    required NotificationActionLabels actions,
  }) async {
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: at,
      notificationDetails: _details(actions, eventId),
      androidScheduleMode: await _scheduleMode(),
      payload: payload,
    );
  }

  @override
  Future<void> cancel(ScheduleEvent event) async {
    await _plugin.cancel(id: _baseId(event.id));
    await _plugin.cancel(id: _snoozeId(event.id));
    for (var day = 1; day <= 7; day++) {
      await _plugin.cancel(id: _idForDay(event.id, day));
    }
  }

  Future<AndroidScheduleMode> _scheduleMode() async {
    final canExact = await _android?.canScheduleExactNotifications() ?? false;
    return canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  NotificationDetails _details(
    NotificationActionLabels labels,
    String eventId,
  ) => NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Напоминания',
      channelDescription: 'Напоминания из чатов расписания',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      enableVibration: true,
      playSound: true,
      actions: <AndroidNotificationAction>[
        // showsUserInterface: true — действие выполняется в основном изоляте
        // (в том числе при холодном старте), лента обновляется сразу.
        AndroidNotificationAction(
          ReminderAction.encodeActionId(ReminderAction.done, eventId),
          labels.done,
          showsUserInterface: true,
        ),
        AndroidNotificationAction(
          ReminderAction.encodeActionId(ReminderAction.snooze, eventId),
          labels.snooze,
          showsUserInterface: true,
        ),
        AndroidNotificationAction(
          ReminderAction.encodeActionId(ReminderAction.skip, eventId),
          labels.skip,
          showsUserInterface: true,
        ),
      ],
    ),
  );

  static int _baseId(String eventId) => (eventId.hashCode & 0x0fffffff) << 4;

  static int _idForDay(String eventId, int day) => _baseId(eventId) + day;

  static int _snoozeId(String eventId) => _baseId(eventId) + 8;
}
