import '../models/repetition.dart';

abstract interface class RepetitionRepository {
  /// Контейнер повторения, привязанный к чату (первый найденный).
  Stream<RepetitionContainer?> watchContainerForChat(String chatId);

  Stream<RepetitionContainer?> watchContainer(String dataItemId);

  Stream<List<RepeatItem>> watchItems(String containerId);

  Future<RepetitionContainer?> getContainer(String dataItemId);

  /// Есть ли у чата привязанный контейнер повторения (первый найденный).
  Future<RepetitionContainer?> getContainerForChat(String chatId);

  Future<RepetitionStats> getStats(String containerId, {DateTime? now});

  /// Создаёт объект «Данных» (тип карточки) и контейнер повторения.
  Future<String> createContainer({
    required String title,
    String? description,
    String? content,
    List<String> tags = const [],
    RepetitionScheduling scheduling = RepetitionScheduling.srs,
    int manualIntervalDays = 1,
    int dailyLimit = 20,
  });

  /// Делает существующий объект-карточки контейнером повторения.
  /// Идемпотентно: если контейнер уже есть, возвращает количество карточек.
  Future<int> ensureContainer(String dataItemId);

  /// Импортирует пары «вопрос — ответ» в существующий контейнер.
  /// Возвращает количество добавленных карточек (дубли пропускаются).
  Future<int> addPairs(String containerId, List<(String, String)> pairs);

  Future<void> updateSettings({
    required String dataItemId,
    RepetitionScheduling? scheduling,
    int? manualIntervalDays,
    int? dailyLimit,
  });

  Future<List<RepeatItem>> dueItems(
    String containerId, {
    DateTime? now,
    int? limit,
  });

  /// Оценивает карточку и рассчитывает следующую дату повторения.
  Future<RepeatItem> review(
    String itemId,
    RepeatRating rating, {
    DateTime? now,
  });

  Future<void> resetProgress(String containerId);
}
