import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../../core/models/chat.dart';
import '../mode_visuals.dart';

class ChatTile extends StatelessWidget {
  const ChatTile({
    super.key,
    required this.summary,
    required this.strings,
    required this.onTap,
  });

  final ChatSummary summary;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chat = summary.chat;
    final modeColor = scheme.primary;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            _Avatar(chat: chat, color: modeColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          chat.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatChatTime(
                          summary.lastMessageAt ?? chat.updatedAt,
                          strings,
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(modeIcon(chat.mode), size: 14, color: modeColor),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          chatPreview(summary, strings),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (chat.pinned)
                        Icon(Icons.push_pin, size: 14, color: scheme.outline),
                      if (chat.muted)
                        Icon(Icons.volume_off, size: 14, color: scheme.outline),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.chat, required this.color});

  final Chat chat;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final file = chat.avatarPath == null ? null : File(chat.avatarPath!);
    final hasImage = file != null && file.existsSync();

    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        image: hasImage
            ? DecorationImage(image: FileImage(file), fit: BoxFit.cover)
            : null,
      ),
      alignment: Alignment.center,
      child: hasImage
          ? null
          : Text(
              chatInitial(chat.title),
              style: TextStyle(
                color: color,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
