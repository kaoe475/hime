/// Режим расписания повторения: автоматический SRS или ручной интервал.
enum RepetitionScheduling {
  srs('srs'),
  manual('manual');

  const RepetitionScheduling(this.id);

  final String id;

  static RepetitionScheduling fromId(String? id) => RepetitionScheduling.values
      .firstWhere((s) => s.id == id, orElse: () => RepetitionScheduling.srs);
}

/// Оценка ответа в SRS.
enum RepeatRating {
  again('again'),
  hard('hard'),
  good('good'),
  easy('easy');

  const RepeatRating(this.id);

  final String id;

  static RepeatRating fromId(String id) => RepeatRating.values.firstWhere(
    (r) => r.id == id,
    orElse: () => RepeatRating.good,
  );
}

enum RepeatState {
  fresh('new'),
  learning('learning'),
  review('review'),
  learned('learned');

  const RepeatState(this.id);

  final String id;

  static RepeatState fromId(String? id) => RepeatState.values.firstWhere(
    (s) => s.id == id,
    orElse: () => RepeatState.fresh,
  );
}

/// Метаданные контейнера повторения. Сам контейнер — объект «Данных» типа карточки.
class RepetitionContainer {
  const RepetitionContainer({
    required this.dataItemId,
    required this.scheduling,
    required this.manualIntervalDays,
    required this.dailyLimit,
    required this.createdAt,
    required this.updatedAt,
  });

  final String dataItemId;
  final RepetitionScheduling scheduling;
  final int manualIntervalDays;
  final int dailyLimit;
  final DateTime createdAt;
  final DateTime updatedAt;

  RepetitionContainer copyWith({
    RepetitionScheduling? scheduling,
    int? manualIntervalDays,
    int? dailyLimit,
    DateTime? updatedAt,
  }) => RepetitionContainer(
    dataItemId: dataItemId,
    scheduling: scheduling ?? this.scheduling,
    manualIntervalDays: manualIntervalDays ?? this.manualIntervalDays,
    dailyLimit: dailyLimit ?? this.dailyLimit,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// Карточка «вопрос — ответ» внутри контейнера.
class RepeatItem {
  const RepeatItem({
    required this.id,
    required this.containerId,
    required this.front,
    required this.back,
    required this.state,
    required this.dueAt,
    required this.intervalDays,
    required this.ease,
    required this.reps,
    required this.lapses,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String containerId;
  final String front;
  final String back;
  final RepeatState state;
  final DateTime dueAt;
  final int intervalDays;
  final double ease;
  final int reps;
  final int lapses;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// Сводка по контейнеру для панели чата.
class RepetitionStats {
  const RepetitionStats({
    required this.total,
    required this.due,
    required this.fresh,
    required this.learned,
  });

  final int total;
  final int due;
  final int fresh;
  final int learned;
}
