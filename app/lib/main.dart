import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'app/router.dart';
import 'core/data/settings_repository.dart';
import 'core/models/reminder_action.dart';
import 'core/notifications/local_notification_scheduler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  late final ProviderContainer container;
  final scheduler = LocalNotificationScheduler(
    onNotificationTap: (payload) {
      if (payload != null && payload.isNotEmpty) {
        appRouter.go('/chats/$payload');
      }
    },
    onNotificationAction: (action, eventId) {
      unawaited(
        container
            .read(reminderServiceProvider)
            .applyAction(action, eventId: eventId)
            .catchError((Object _) {}),
      );
    },
  );
  // Уведомления не должны блокировать запуск: если плагин недоступен
  // (например, не хватает ресурса или разрешения), приложение всё равно стартует.
  try {
    await scheduler.initialize();
  } catch (error, stack) {
    debugPrint('Notification init failed: $error\n$stack');
  }
  NotificationResponse? launchResponse;
  try {
    launchResponse = await scheduler.launchResponse();
  } catch (error, stack) {
    debugPrint('Notification launch response failed: $error\n$stack');
  }

  container = ProviderContainer(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(
        SharedPrefsSettingsRepository(prefs),
      ),
      reminderSchedulerProvider.overrideWithValue(scheduler),
    ],
  );

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: HiMeApp(router: appRouter),
    ),
  );

  final response = launchResponse;
  if (response != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final parsed = ReminderAction.parseActionId(response.actionId);
      if (parsed != null) {
        unawaited(
          container
              .read(reminderServiceProvider)
              .applyAction(parsed.action, eventId: parsed.eventId)
              .catchError((Object _) {}),
        );
        return;
      }
      final payload = response.payload;
      if (payload != null && payload.isNotEmpty) {
        appRouter.go('/chats/$payload');
      }
    });
  }
}
