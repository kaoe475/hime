import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/i18n/app_strings.dart';
import '../../shell/presentation/app_shell.dart';
import 'widgets/chat_tile.dart';

class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(stringsProvider);
    final chats = ref.watch(chatsProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      floatingActionButton: chats.value?.isNotEmpty == true
          ? FloatingActionButton(
              onPressed: () => context.push('/create-chat'),
              tooltip: strings.createChat,
              child: const Icon(Icons.add_comment_outlined),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            TabHeader(
              title: strings.chatsTitle,
              actions: [
                IconButton(
                  onPressed: () => showSoon(context, strings),
                  icon: const Icon(Icons.search),
                  tooltip: strings.search,
                ),
              ],
            ),
            Expanded(
              child: chats.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => _ErrorView(
                  strings: strings,
                  onRetry: () => ref.invalidate(chatsProvider),
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return _EmptyChats(
                      title: strings.chatsEmptyTitle,
                      body: strings.chatsEmptyBody,
                      button: strings.createChat,
                      onCreate: () => context.push('/create-chat'),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: items.length,
                    separatorBuilder: (context, index) => Padding(
                      padding: const EdgeInsets.only(left: 80),
                      child: Divider(
                        color: scheme.outlineVariant.withValues(alpha: 0.3),
                      ),
                    ),
                    itemBuilder: (context, index) {
                      final summary = items[index];
                      return ChatTile(
                        summary: summary,
                        strings: strings,
                        onTap: () => context.push('/chats/${summary.chat.id}'),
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

class _EmptyChats extends StatelessWidget {
  const _EmptyChats({
    required this.title,
    required this.body,
    required this.button,
    required this.onCreate,
  });

  final String title;
  final String body;
  final String button;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Icon(
                Icons.forum_outlined,
                size: 40,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant, height: 1.4),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: Text(button),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.strings, required this.onRetry});

  final AppStrings strings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 40),
          const SizedBox(height: 12),
          Text(strings.errorTitle),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: Text(strings.retry)),
        ],
      ),
    );
  }
}
