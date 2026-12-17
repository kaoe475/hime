import 'chat_mode.dart';

/// Чат — главная единица приложения.
class Chat {
  const Chat({
    required this.id,
    required this.title,
    required this.mode,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.avatarPath,
    this.pinned = false,
    this.archived = false,
    this.muted = false,
  });

  final String id;
  final String title;
  final String? description;
  final String? avatarPath;
  final ChatMode mode;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool pinned;
  final bool archived;
  final bool muted;

  Chat copyWith({
    String? title,
    String? description,
    String? avatarPath,
    ChatMode? mode,
    DateTime? updatedAt,
    bool? pinned,
    bool? archived,
    bool? muted,
  }) => Chat(
    id: id,
    title: title ?? this.title,
    description: description ?? this.description,
    avatarPath: avatarPath ?? this.avatarPath,
    mode: mode ?? this.mode,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    pinned: pinned ?? this.pinned,
    archived: archived ?? this.archived,
    muted: muted ?? this.muted,
  );
}

/// Строка списка чатов: сам чат + превью последнего сообщения.
class ChatSummary {
  const ChatSummary({required this.chat, this.lastMessage, this.lastMessageAt});

  final Chat chat;
  final String? lastMessage;
  final DateTime? lastMessageAt;
}
