/// Действие пользователя по напоминанию.
///
/// Используется и как id кнопки в уведомлении (`done:<eventId>`), и как
/// статус, который сохраняется в сообщении-напоминании.
enum ReminderAction {
  done('done'),
  snooze('snooze'),
  skip('skip');

  const ReminderAction(this.id);

  final String id;

  static ReminderAction? fromId(String? value) {
    if (value == null) return null;
    for (final action in values) {
      if (action.id == value) return action;
    }
    return null;
  }

  /// Id кнопки уведомления: `action:eventId`.
  static String encodeActionId(ReminderAction action, String eventId) =>
      '${action.id}:$eventId';

  /// Разбирает id кнопки уведомления. Возвращает null для обычного нажатия
  /// на уведомление (без действия).
  static ({ReminderAction action, String eventId})? parseActionId(
    String? actionId,
  ) {
    if (actionId == null) return null;
    final separator = actionId.indexOf(':');
    if (separator <= 0 || separator == actionId.length - 1) return null;
    final action = fromId(actionId.substring(0, separator));
    final eventId = actionId.substring(separator + 1);
    if (action == null || eventId.isEmpty) return null;
    return (action: action, eventId: eventId);
  }
}
