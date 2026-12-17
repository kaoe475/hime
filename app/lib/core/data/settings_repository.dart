import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';

abstract interface class SettingsRepository {
  Future<AppSettings> load();

  Future<void> save(AppSettings settings);

  /// Момент последней обработки сработавших напоминаний.
  Future<DateTime?> loadReminderCursor();

  Future<void> saveReminderCursor(DateTime cursor);
}

class SharedPrefsSettingsRepository implements SettingsRepository {
  SharedPrefsSettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _themeKey = 'theme';
  static const _languageKey = 'language';
  static const _dataViewKey = 'data_view';
  static const _reminderCursorKey = 'reminder_cursor';

  @override
  Future<AppSettings> load() async => AppSettings(
    theme: ThemePreference.fromId(_prefs.getString(_themeKey)),
    languageCode: _prefs.getString(_languageKey) ?? 'ru',
    dataView: DataViewMode.fromId(_prefs.getString(_dataViewKey)),
  );

  @override
  Future<void> save(AppSettings settings) async {
    await _prefs.setString(_themeKey, settings.theme.id);
    await _prefs.setString(_languageKey, settings.languageCode);
    await _prefs.setString(_dataViewKey, settings.dataView.id);
  }

  @override
  Future<DateTime?> loadReminderCursor() async {
    final raw = _prefs.getString(_reminderCursorKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  @override
  Future<void> saveReminderCursor(DateTime cursor) async {
    await _prefs.setString(_reminderCursorKey, cursor.toIso8601String());
  }
}
