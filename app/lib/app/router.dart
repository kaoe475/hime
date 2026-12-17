import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/chats/presentation/chat_screen.dart';
import '../features/chats/presentation/chats_screen.dart';
import '../features/chats/presentation/create_chat_screen.dart';
import '../features/data/presentation/data_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/shell/presentation/app_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/chats',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          AppShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/chats',
              builder: (context, state) => const ChatsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/data',
              builder: (context, state) => const DataScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/chats/:chatId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) =>
          ChatScreen(chatId: state.pathParameters['chatId']!),
    ),
    GoRoute(
      path: '/create-chat',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const CreateChatScreen(),
    ),
  ],
);
