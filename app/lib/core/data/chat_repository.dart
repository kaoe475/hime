import '../models/chat.dart';
import '../models/chat_mode.dart';
import '../models/message.dart';

abstract interface class ChatRepository {
  Stream<List<ChatSummary>> watchChats();

  Stream<Chat?> watchChat(String chatId);

  Stream<List<Message>> watchMessages(String chatId);

  Future<Chat?> getChat(String chatId);

  Future<String> createChat({
    required String title,
    required ChatMode mode,
    String? description,
    String? avatarPath,
  });

  Future<void> addMessage({
    required String chatId,
    required String text,
    MessageRole role = MessageRole.user,
    MessageKind kind = MessageKind.text,
  });

  Future<void> deleteChat(String chatId);
}
