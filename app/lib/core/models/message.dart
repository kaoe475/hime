import 'reminder_action.dart';

enum MessageRole { user, bot, system, plugin }

enum MessageKind { text, reminder, test, card, summary, error }

/// Сообщение ленты. [text] — универсальное содержимое на первом этапе.
class Message {
  const Message({
    required this.id,
    required this.chatId,
    required this.role,
    required this.kind,
    required this.text,
    required this.createdAt,
    this.refId,
    this.action,
  });

  final String id;
  final String chatId;
  final MessageRole role;
  final MessageKind kind;
  final String text;
  final DateTime createdAt;

  /// Id события расписания для напоминаний.
  final String? refId;

  /// Решение пользователя по напоминанию; null — ещё не обработано.
  final ReminderAction? action;
}
