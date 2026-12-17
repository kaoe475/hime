enum DataType {
  note('note'),
  link('link'),
  file('file'),
  card('card'),
  list('list'),
  dictionary('dictionary'),
  table('table'),
  code('code');

  const DataType(this.id);

  final String id;

  static DataType fromId(String id) => DataType.values.firstWhere(
    (t) => t.id == id,
    orElse: () => DataType.note,
  );
}

/// Объект библиотеки «Данные». Единый источник истины для чатов.
class DataItem {
  const DataItem({
    required this.id,
    required this.type,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.content,
    this.sourceUrl,
    this.filePath,
    this.tags = const [],
  });

  final String id;
  final DataType type;
  final String title;
  final String? description;
  final String? content;
  final String? sourceUrl;
  final String? filePath;

  /// Теги в нижнем регистре, без повторов.
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;
}
