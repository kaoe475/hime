import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/chat_repository.dart';
import '../core/data/data_repository.dart';
import '../core/data/drift_chat_repository.dart';
import '../core/data/drift_data_repository.dart';
import '../core/data/drift_repetition_repository.dart';
import '../core/data/drift_schedule_repository.dart';
import '../core/data/repetition_repository.dart';
import '../core/data/schedule_repository.dart';
import '../core/data/settings_repository.dart';
import '../core/database/app_database.dart';
import '../core/i18n/app_strings.dart';
import '../core/models/app_settings.dart';
import '../core/models/chat.dart';
import '../core/models/data_item.dart';
import '../core/models/message.dart';
import '../core/models/repetition.dart';
import '../core/models/schedule_event.dart';
import '../core/notifications/local_notification_scheduler.dart';
import '../core/notifications/reminder_scheduler.dart';
import '../core/services/attachment_store.dart';
import '../core/services/backup_service.dart';
import '../core/services/reminder_service.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Переопределяется в `main()` уже инициализированным экземпляром.
final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => LocalNotificationScheduler(),
);

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => DriftChatRepository(
    ref.watch(databaseProvider),
    ref.watch(reminderSchedulerProvider),
  ),
);

final scheduleRepositoryProvider = Provider<ScheduleRepository>(
  (ref) => DriftScheduleRepository(
    ref.watch(databaseProvider),
    ref.watch(reminderSchedulerProvider),
  ),
);

final dataRepositoryProvider = Provider<DataRepository>(
  (ref) => DriftDataRepository(ref.watch(databaseProvider)),
);

final repetitionRepositoryProvider = Provider<RepetitionRepository>(
  (ref) => DriftRepetitionRepository(
    ref.watch(databaseProvider),
    ref.watch(dataRepositoryProvider),
  ),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => throw StateError('settingsRepositoryProvider must be overridden'),
);

final settingsProvider = AsyncNotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() => ref.read(settingsRepositoryProvider).load();

  Future<void> setTheme(ThemePreference theme) async {
    final current = state.value ?? const AppSettings();
    final next = current.copyWith(theme: theme);
    state = AsyncData(next);
    await ref.read(settingsRepositoryProvider).save(next);
  }

  Future<void> setLanguage(String languageCode) async {
    final current = state.value ?? const AppSettings();
    final next = current.copyWith(languageCode: languageCode);
    state = AsyncData(next);
    await ref.read(settingsRepositoryProvider).save(next);
  }

  Future<void> setDataView(DataViewMode view) async {
    final current = state.value ?? const AppSettings();
    final next = current.copyWith(dataView: view);
    state = AsyncData(next);
    await ref.read(settingsRepositoryProvider).save(next);
  }
}

final attachmentStoreProvider = Provider<AttachmentStore>(
  (ref) => AttachmentStore(),
);

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    db: ref.watch(databaseProvider),
    scheduler: ref.watch(reminderSchedulerProvider),
    settingsRepository: ref.watch(settingsRepositoryProvider),
    attachments: ref.watch(attachmentStoreProvider),
    strings: ref.watch(stringsProvider),
  );
});

final reminderServiceProvider = Provider<ReminderService>((ref) {
  return ReminderService(
    db: ref.watch(databaseProvider),
    scheduler: ref.watch(reminderSchedulerProvider),
    settingsRepository: ref.watch(settingsRepositoryProvider),
    strings: ref.watch(stringsProvider),
  );
});

final stringsProvider = Provider<AppStrings>((ref) {
  final settings = ref.watch(settingsProvider).value ?? const AppSettings();
  return AppStrings(settings.languageCode);
});

final themeModeProvider = Provider<ThemeMode>((ref) {
  final preference =
      ref.watch(settingsProvider).value?.theme ?? ThemePreference.system;
  return switch (preference) {
    ThemePreference.system => ThemeMode.system,
    ThemePreference.light => ThemeMode.light,
    ThemePreference.dark => ThemeMode.dark,
  };
});

final chatsProvider = StreamProvider<List<ChatSummary>>(
  (ref) => ref.watch(chatRepositoryProvider).watchChats(),
);

final chatProvider = StreamProvider.family<Chat?, String>(
  (ref, chatId) => ref.watch(chatRepositoryProvider).watchChat(chatId),
);

final messagesProvider = StreamProvider.family<List<Message>, String>(
  (ref, chatId) => ref.watch(chatRepositoryProvider).watchMessages(chatId),
);

final remindersProvider = StreamProvider.family<List<ScheduleEvent>, String>(
  (ref, chatId) => ref.watch(scheduleRepositoryProvider).watchForChat(chatId),
);

final dataItemsProvider = StreamProvider<List<DataItem>>(
  (ref) => ref.watch(dataRepositoryProvider).watchAll(),
);

final dataSearchProvider = FutureProvider.autoDispose
    .family<List<DataItem>, String>((ref, query) {
      return ref.watch(dataRepositoryProvider).search(query);
    });

final repetitionContainerProvider =
    StreamProvider.family<RepetitionContainer?, String>(
      (ref, chatId) =>
          ref.watch(repetitionRepositoryProvider).watchContainerForChat(chatId),
    );

final repeatItemsProvider = StreamProvider.family<List<RepeatItem>, String>(
  (ref, containerId) =>
      ref.watch(repetitionRepositoryProvider).watchItems(containerId),
);
