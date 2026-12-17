import '../models/data_item.dart';

abstract interface class DataRepository {
  Stream<List<DataItem>> watchAll();

  Future<String> add({
    required DataType type,
    required String title,
    String? description,
    String? content,
    String? sourceUrl,
    String? filePath,
    List<String> tags = const [],
  });

  Future<void> update(DataItem item);

  Future<DataItem?> getById(String id);

  Future<void> delete(String id);

  Future<List<DataItem>> search(String query);

  /// Прикрепляет объект к чату: связь в `chat_data_links` + карточка в ленте.
  Future<void> attachToChat({
    required String chatId,
    required DataItem item,
  });

  /// Открепляет объект от чата и убирает его карточку из ленты.
  Future<void> detachFromChat({
    required String chatId,
    required String dataItemId,
  });
}
