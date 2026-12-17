enum DataViewMode {
  list('list'),
  grid('grid');

  const DataViewMode(this.id);

  final String id;

  static DataViewMode fromId(String? id) => DataViewMode.values.firstWhere(
    (v) => v.id == id,
    orElse: () => DataViewMode.list,
  );
}

enum ThemePreference {
  system('system'),
  light('light'),
  dark('dark');

  const ThemePreference(this.id);

  final String id;

  static ThemePreference fromId(String? id) => ThemePreference.values
      .firstWhere((t) => t.id == id, orElse: () => ThemePreference.system);
}

class AppSettings {
  const AppSettings({
    this.theme = ThemePreference.system,
    this.languageCode = 'ru',
    this.dataView = DataViewMode.list,
  });

  final ThemePreference theme;
  final String languageCode;
  final DataViewMode dataView;

  AppSettings copyWith({
    ThemePreference? theme,
    String? languageCode,
    DataViewMode? dataView,
  }) => AppSettings(
    theme: theme ?? this.theme,
    languageCode: languageCode ?? this.languageCode,
    dataView: dataView ?? this.dataView,
  );
}
