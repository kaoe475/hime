import '../database/app_database.dart';
import '../models/chat.dart';
import '../models/chat_mode.dart';
import '../models/data_item.dart';
import '../models/message.dart';
import '../models/reminder_action.dart';
import '../models/schedule_event.dart';

extension ChatRowX on ChatRow {
  Chat toDomain() => Chat(
    id: id,
    title: title,
    description: description,
    avatarPath: avatarPath,
    mode: ChatMode.fromId(mode),
    createdAt: createdAt,
    updatedAt: updatedAt,
    pinned: pinned,
    archived: archived,
    muted: muted,
  );
}

extension MessageRowX on MessageRow {
  Message toDomain() => Message(
    id: id,
    chatId: chatId,
    role: MessageRole.values.firstWhere(
      (r) => r.name == role,
      orElse: () => MessageRole.system,
    ),
    kind: MessageKind.values.firstWhere(
      (k) => k.name == kind,
      orElse: () => MessageKind.text,
    ),
    text: body,
    createdAt: createdAt,
    refId: refId,
    action: ReminderAction.fromId(action),
  );
}

extension ScheduleEventRowX on ScheduleEventRow {
  ScheduleEvent toDomain() => ScheduleEvent(
    id: id,
    chatId: chatId,
    action: action,
    timeMinutes: timeMinutes,
    weekdaysMask: weekdaysMask,
    oneOffDate: oneOffDate,
    enabled: enabled,
    createdAt: createdAt,
  );
}

extension DataItemRowX on DataItemRow {
  DataItem toDomain({List<String> tags = const []}) => DataItem(
    id: id,
    type: DataType.fromId(type),
    title: title,
    description: description,
    content: content,
    sourceUrl: sourceUrl,
    filePath: filePath,
    tags: tags,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
