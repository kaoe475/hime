/// Режим чата. Ровно один на чат, задаёт поведение ленты.
/// [id] сохраняется в базе — менять без миграции нельзя.
enum ChatMode {
  schedule('schedule'),
  repetition('repetition'),
  triage('triage'),
  plugin('plugin');

  const ChatMode(this.id);

  final String id;

  static ChatMode fromId(String id) => ChatMode.values.firstWhere(
    (m) => m.id == id,
    orElse: () => ChatMode.schedule,
  );
}

/// Насколько режим зависит от внешних условий.
enum ModeDependency { none, ai, aiOptional, data, plugin }

extension ChatModeX on ChatMode {
  List<ModeDependency> get dependencies => switch (this) {
    ChatMode.schedule => const [ModeDependency.none],
    ChatMode.repetition => const [ModeDependency.data],
    ChatMode.triage => const [ModeDependency.aiOptional, ModeDependency.data],
    ChatMode.plugin => const [ModeDependency.plugin],
  };
}
