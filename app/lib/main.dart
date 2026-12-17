import 'dart:async';

import 'package:material_ui/material_ui.dart';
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
  await scheduler.initialize();
  final launchResponse = await scheduler.launchResponse();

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

  if (launchResponse != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final parsed = ReminderAction.parseActionId(launchResponse.actionId);
      if (parsed != null) {
        unawaited(
          container
              .read(reminderServiceProvider)
              .applyAction(parsed.action, eventId: parsed.eventId)
              .catchError((Object _) {}),
        );
        return;
      }
      final payload = launchResponse.payload;
      if (payload != null && payload.isNotEmpty) {
        appRouter.go('/chats/$payload');
      }
    });
  }
}
