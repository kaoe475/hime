import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/models/chat.dart';
import '../../../core/models/chat_mode.dart';
import '../../../core/models/data_item.dart';
import '../../../core/models/message.dart';
import '../../../core/models/reminder_action.dart';
import '../../../core/models/schedule_event.dart';
import '../../../core/models/schedule_time.dart';
import '../../../core/services/data_import_service.dart';
import '../../data/presentation/data_type_visuals.dart';
import '../../repetition/presentation/repetition_panel.dart';
import 'mode_visuals.dart';
import 'widgets/reminder_dialog.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.chatId});

  final String chatId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(stringsProvider);
    final chatAsync = ref.watch(chatProvider(widget.chatId));
    final allDataItems =
        ref.watch(dataItemsProvider).value ?? const <DataItem>[];
    final dataById = {for (final item in allDataItems) item.id: item};

    ref.listen(messagesProvider(widget.chatId), (previous, next) {
      if (next.hasValue) _scrollToBottom();
    });

    final chat = chatAsync.value;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/chats'),
        ),
        titleSpacing: 0,
        title: chat == null
            ? Text(strings.appName)
            : Row(
                children: [
                  _MiniAvatar(chat: chat),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          chat.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          modeLabel(strings, chat.mode),
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        actions: [
          if (chat?.mode == ChatMode.schedule)
            IconButton(
              tooltip: strings.reminders,
              icon: const Icon(Icons.alarm),
              onPressed: () => _showReminders(chat!),
            ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'delete') _confirmDelete(chat);
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    const Icon(Icons.delete_outline, size: 20),
                    const SizedBox(width: 8),
                    Text(strings.delete),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: chatAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text(strings.errorTitle)),
        data: (chat) {
          if (chat == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.chat_bubble_outline, size: 40),
                  const SizedBox(height: 8),
                  Text(strings.noMessages),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => context.go('/chats'),
                    child: Text(strings.back),
                  ),
                ],
              ),
            );
          }
          final messages = ref.watch(messagesProvider(widget.chatId));
          return Column(
            children: [
              if (chat.mode == ChatMode.repetition)
                RepetitionPanel(chatId: widget.chatId, chatTitle: chat.title),
              Expanded(
                child: messages.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => Center(child: Text(strings.errorTitle)),
                  data: (items) => items.isEmpty
                      ? Center(
                          child: Text(
                            strings.noMessages,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final message = items[items.length - 1 - index];
                            final canAct =
                                message.kind == MessageKind.reminder &&
                                message.refId != null &&
                                message.action == null;
                            final isCard = message.kind == MessageKind.card;
                            final linkedItem = isCard && message.refId != null
                                ? dataById[message.refId]
                                : null;
                            return _MessageBubble(
                              message: message,
                              strings: strings,
                              dataItem: linkedItem,
                              onCardTap: isCard
                                  ? () => _openDataPreview(
                                      message,
                                      linkedItem,
                                      strings,
                                    )
                                  : null,
                              onReminderAction: canAct
                                  ? (action) =>
                                        _applyReminderAction(message, action)
                                  : null,
                            );
                          },
                        ),
                ),
              ),
              _Composer(
                controller: _inputController,
                hint: strings.messageHint,
                attachTooltip: strings.attachData,
                sending: _sending,
                onAttach: () => _showAttachSheet(
                  strings,
                  _linkedDataIds(messages.value ?? const []),
                ),
                onSend: () => _sendMessage(strings),
              ),
            ],
          );
        },
      ),
    );
  }

  Set<String> _linkedDataIds(Iterable<Message> messages) => {
    for (final message in messages)
      if (message.kind == MessageKind.card && message.refId != null)
        message.refId!,
  };

  Future<void> _showAttachSheet(
    AppStrings strings,
    Set<String> linkedIds,
  ) async {
    final item = await showModalBottomSheet<DataItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) =>
          _AttachDataSheet(strings: strings, linkedIds: linkedIds),
    );
    if (item == null) return;
    try {
      await ref
          .read(dataRepositoryProvider)
          .attachToChat(chatId: widget.chatId, item: item);
      final chat = await ref
          .read(chatRepositoryProvider)
          .getChat(widget.chatId);
      if (chat?.mode == ChatMode.repetition && item.type == DataType.card) {
        final repRepo = ref.read(repetitionRepositoryProvider);
        final existing = await repRepo.getContainerForChat(widget.chatId);
        if (existing == null) {
          await repRepo.ensureContainer(item.id);
        } else {
          final content = item.content;
          if (content != null && content.trim().isNotEmpty) {
            final pairs = DataImportService.parsePairs(content);
            if (pairs.isNotEmpty) {
              await repRepo.addPairs(existing.dataItemId, pairs);
            }
          }
        }
      }
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.errorTitle)));
    }
  }

  Future<void> _openDataPreview(
    Message message,
    DataItem? item,
    AppStrings strings,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _DataPreviewSheet(
        strings: strings,
        item: item,
        fallbackTitle: message.text,
        onDetach: item == null
            ? null
            : () async {
                Navigator.of(sheetContext).pop();
                try {
                  await ref
                      .read(dataRepositoryProvider)
                      .detachFromChat(
                        chatId: widget.chatId,
                        dataItemId: item.id,
                      );
                } catch (_) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(strings.errorTitle)));
                }
              },
      ),
    );
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Future<void> _sendMessage(AppStrings strings) async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    _inputController.clear();
    try {
      await ref
          .read(chatRepositoryProvider)
          .addMessage(chatId: widget.chatId, text: text);
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.errorTitle)));
      _inputController.text = text;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _applyReminderAction(
    Message message,
    ReminderAction action,
  ) async {
    final eventId = message.refId;
    if (eventId == null) return;
    try {
      await ref
          .read(reminderServiceProvider)
          .applyAction(action, eventId: eventId);
    } catch (_) {
      if (!mounted) return;
      final strings = ref.read(stringsProvider);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.errorTitle)));
    }
  }

  Future<void> _showReminders(Chat chat) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) =>
          _RemindersSheet(chatId: widget.chatId, chatTitle: chat.title),
    );
  }

  Future<void> _confirmDelete(Chat? chat) async {
    if (chat == null) return;
    final strings = ref.read(stringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.deleteChatTitle),
        content: Text(strings.deleteChatBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(chatRepositoryProvider).deleteChat(widget.chatId);
    if (!mounted) return;
    context.go('/chats');
  }
}

class _MiniAvatar extends StatelessWidget {
  const _MiniAvatar({required this.chat});

  final Chat chat;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final path = chat.avatarPath;
    final file = path == null ? null : File(path);
    final fallback = Center(
      child: Icon(
        modeIcon(chat.mode),
        size: 20,
        color: scheme.onPrimaryContainer,
      ),
    );
    return Container(
      width: 38,
      height: 38,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: file != null && file.existsSync()
          ? Image.file(
              file,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => fallback,
            )
          : fallback,
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.strings,
    this.dataItem,
    this.onCardTap,
    this.onReminderAction,
  });

  final Message message;
  final AppStrings strings;
  final DataItem? dataItem;
  final VoidCallback? onCardTap;
  final void Function(ReminderAction action)? onReminderAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUser = message.role == MessageRole.user;
    final isSystem = message.role == MessageRole.system;

    if (isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
        child: Text(
          message.text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
        ),
      );
    }

    final bubbleColor = isUser
        ? scheme.primary
        : scheme.surfaceContainerHighest.withValues(alpha: 0.7);
    final textColor = isUser ? scheme.onPrimary : scheme.onSurface;
    final isCard = message.kind == MessageKind.card;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: onCardTap,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
          ),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isUser ? 18 : 5),
              bottomRight: Radius.circular(isUser ? 5 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: isUser
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (message.kind == MessageKind.reminder)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.alarm, size: 14, color: textColor),
                      const SizedBox(width: 4),
                      Text(
                        strings.reminders,
                        style: TextStyle(
                          fontSize: 11,
                          color: textColor.withValues(alpha: 0.8),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              if (isCard) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.library_books_outlined,
                        size: 14,
                        color: textColor.withValues(alpha: 0.8),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        strings.dataCardLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: textColor.withValues(alpha: 0.8),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      dataTypeIcon(dataItem?.type ?? DataType.note),
                      size: 22,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dataItem?.title ?? message.text,
                            style: TextStyle(
                              color: textColor,
                              height: 1.3,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            dataItem == null
                                ? strings.cardMissing
                                : (dataItem!.description ??
                                      dataItem!.sourceUrl ??
                                      dataTypeLabel(strings, dataItem!.type)),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: textColor.withValues(alpha: 0.75),
                              height: 1.3,
                            ),
                          ),
                          if (dataItem != null &&
                              dataItem!.tags.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              dataItem!.tags.map((tag) => '#$tag').join(' '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ] else
                Text(
                  message.text,
                  style: TextStyle(
                    color: textColor,
                    height: 1.35,
                    fontSize: 15,
                  ),
                ),
              const SizedBox(height: 3),
              Text(
                '${message.createdAt.hour.toString().padLeft(2, '0')}:'
                '${message.createdAt.minute.toString().padLeft(2, '0')}',
                style: TextStyle(
                  fontSize: 10.5,
                  color: textColor.withValues(alpha: 0.6),
                ),
              ),
              if (message.kind == MessageKind.reminder) ...[
                const SizedBox(height: 6),
                if (message.action != null)
                  _ReminderStatus(action: message.action!, strings: strings)
                else if (onReminderAction != null)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _ReminderActionChip(
                        label: strings.reminderActionDone,
                        icon: Icons.check,
                        onPressed: () => onReminderAction!(ReminderAction.done),
                      ),
                      _ReminderActionChip(
                        label: strings.reminderActionSnooze,
                        icon: Icons.snooze,
                        onPressed: () =>
                            onReminderAction!(ReminderAction.snooze),
                      ),
                      _ReminderActionChip(
                        label: strings.reminderActionSkip,
                        icon: Icons.close,
                        onPressed: () => onReminderAction!(ReminderAction.skip),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ReminderActionChip extends StatelessWidget {
  const _ReminderActionChip({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 15),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      onPressed: onPressed,
    );
  }
}

class _ReminderStatus extends StatelessWidget {
  const _ReminderStatus({required this.action, required this.strings});

  final ReminderAction action;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (label, icon) = switch (action) {
      ReminderAction.done => (strings.reminderStatusDone, Icons.check_circle),
      ReminderAction.snooze => (strings.reminderStatusSnooze, Icons.snooze),
      ReminderAction.skip => (strings.reminderStatusSkip, Icons.block),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: scheme.primary),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: scheme.primary,
          ),
        ),
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.hint,
    required this.attachTooltip,
    required this.sending,
    required this.onAttach,
    required this.onSend,
  });

  final TextEditingController controller;
  final String hint;
  final String attachTooltip;
  final bool sending;
  final VoidCallback onAttach;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              tooltip: attachTooltip,
              onPressed: onAttach,
              icon: const Icon(Icons.attach_file),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: hint,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: sending ? null : onSend,
              icon: sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachDataSheet extends ConsumerStatefulWidget {
  const _AttachDataSheet({required this.strings, required this.linkedIds});

  final AppStrings strings;
  final Set<String> linkedIds;

  @override
  ConsumerState<_AttachDataSheet> createState() => _AttachDataSheetState();
}

class _AttachDataSheetState extends ConsumerState<_AttachDataSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final scheme = Theme.of(context).colorScheme;
    final itemsAsync = ref.watch(dataItemsProvider);

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.68,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.attachData,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: strings.dataSearchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: itemsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(child: Text(strings.errorTitle)),
                data: (items) {
                  if (items.isEmpty) {
                    return Center(
                      child: Text(
                        strings.attachDataEmpty,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    );
                  }
                  final query = _query.toLowerCase();
                  final available = items
                      .where((item) => !widget.linkedIds.contains(item.id))
                      .where((item) {
                        if (query.isEmpty) return true;
                        return item.title.toLowerCase().contains(query) ||
                            (item.description ?? '').toLowerCase().contains(
                              query,
                            );
                      })
                      .toList();
                  if (available.isEmpty) {
                    return Center(
                      child: Text(
                        strings.attachDataNoMatch,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: available.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: scheme.outlineVariant.withValues(alpha: 0.3),
                    ),
                    itemBuilder: (context, index) {
                      final item = available[index];
                      final preview = item.description ?? item.sourceUrl ?? '';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            dataTypeIcon(item.type),
                            color: scheme.primary,
                            size: 21,
                          ),
                        ),
                        title: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          preview.isEmpty
                              ? dataTypeLabel(strings, item.type)
                              : preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => Navigator.of(context).pop(item),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DataPreviewSheet extends StatelessWidget {
  const _DataPreviewSheet({
    required this.strings,
    required this.item,
    required this.fallbackTitle,
    this.onDetach,
  });

  final AppStrings strings;
  final DataItem? item;
  final String fallbackTitle;
  final VoidCallback? onDetach;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = item;
    final tags = current?.tags ?? const <String>[];
    final body = current == null
        ? strings.cardMissing
        : (current.content ??
              current.sourceUrl ??
              current.filePath?.split('/').last ??
              current.description);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                dataTypeIcon(current?.type ?? DataType.note),
                color: scheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      current?.title ?? fallbackTitle,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (current != null)
                      Text(
                        dataTypeLabel(strings, current.type),
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final tag in tags)
                  Chip(
                    label: Text('#$tag', style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                  ),
              ],
            ),
          ],
          if (current?.description != null) ...[
            const SizedBox(height: 12),
            Text(
              current!.description!,
              style: TextStyle(color: scheme.onSurfaceVariant, height: 1.35),
            ),
          ],
          if (body != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                body,
                style: const TextStyle(height: 1.35, fontSize: 14.5),
              ),
            ),
          ],
          if (onDetach != null) ...[
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: onDetach,
              style: TextButton.styleFrom(foregroundColor: scheme.error),
              icon: const Icon(Icons.link_off, size: 18),
              label: Text(strings.unlinkFromChat),
            ),
          ],
        ],
      ),
    );
  }
}

class _RemindersSheet extends ConsumerWidget {
  const _RemindersSheet({required this.chatId, required this.chatTitle});

  final String chatId;
  final String chatTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(stringsProvider);
    final reminders = ref.watch(remindersProvider(chatId));
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.reminders,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _add(context, ref, strings),
                icon: const Icon(Icons.add, size: 18),
                label: Text(strings.addReminder),
              ),
            ],
          ),
          const SizedBox(height: 12),
          reminders.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Padding(
              padding: const EdgeInsets.all(24),
              child: Text(strings.errorTitle),
            ),
            data: (items) {
              if (items.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.alarm_off,
                          size: 36,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          strings.scheduleEmptyBody,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (context, index) => const Divider(),
                  itemBuilder: (context, index) {
                    final event = items[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: scheme.primaryContainer.withValues(
                          alpha: 0.6,
                        ),
                        child: const Icon(Icons.alarm, size: 18),
                      ),
                      title: Text(event.action),
                      subtitle: Text(_describe(event, strings)),
                      trailing: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => ref
                            .read(scheduleRepositoryProvider)
                            .delete(event.id),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _describe(ScheduleEvent event, AppStrings strings) {
    final time = ScheduleTime.formatTime(event.timeMinutes);
    final oneOff = event.oneOffDate;
    if (oneOff != null) {
      return '$time · ${strings.formatDate(oneOff)}';
    }
    final days = ScheduleTime.weekdaysOf(event.weekdaysMask)
        .map(strings.weekdayShort)
        .join(', ');
    return days.isEmpty ? time : '$time · $days';
  }

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
  ) async {
    final draft = await showReminderDialog(context, strings);
    if (draft == null) return;

    await ref.read(reminderSchedulerProvider).requestPermissions();
    await ref
        .read(scheduleRepositoryProvider)
        .add(
          chatId: chatId,
          action: draft.action,
          timeMinutes: draft.timeMinutes,
          weekdaysMask: draft.isOneOff
              ? 0
              : ScheduleTime.weekdayMask(draft.weekdays),
          oneOffDate: draft.date,
          notificationTitle: strings.notificationTitle(draft.action),
          notificationBody: strings.notificationBody,
          notificationActions: strings.notificationActions,
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${strings.reminderTime}: '
            '${ScheduleTime.formatTime(draft.timeMinutes)}',
          ),
        ),
      );
  }
}
