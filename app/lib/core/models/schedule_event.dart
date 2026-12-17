/// Элемент расписания.
///
/// [weekdaysMask] — битовая маска: бит 0 — понедельник, бит 6 — воскресенье.
/// [oneOffDate] — разовое событие; если задано, маска игнорируется.
class ScheduleEvent {
  const ScheduleEvent({
    required this.id,
    required this.chatId,
    required this.action,
    required this.timeMinutes,
    required this.weekdaysMask,
    required this.enabled,
    required this.createdAt,
    this.oneOffDate,
  });

  final String id;
  final String chatId;
  final String action;
  final int timeMinutes;
  final int weekdaysMask;
  final DateTime? oneOffDate;
  final bool enabled;
  final DateTime createdAt;
}
