import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers.dart';
import 'theme.dart';

class HiMeApp extends ConsumerStatefulWidget {
  const HiMeApp({super.key, required this.router});

  final GoRouter router;

  @override
  ConsumerState<HiMeApp> createState() => _HiMeAppState();
}

class _HiMeAppState extends ConsumerState<HiMeApp> with WidgetsBindingObserver {
  Timer? _reminderTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _materializeDue());
    _reminderTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _materializeDue(),
    );
  }

  @override
  void dispose() {
    _reminderTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _materializeDue();
  }

  /// Переносит сработавшие напоминания в ленту чатов.
  Future<void> _materializeDue() async {
    if (WidgetsBinding.instance.lifecycleState != null &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    try {
      await ref.read(reminderServiceProvider).materializeDue();
    } catch (_) {
      // Фоновая задача не должна ронять интерфейс.
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final languageCode =
        ref.watch(settingsProvider).value?.languageCode ?? 'ru';

    return MaterialApp.router(
      title: 'HiMe',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: themeMode,
      routerConfig: widget.router,
      locale: Locale(languageCode),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
