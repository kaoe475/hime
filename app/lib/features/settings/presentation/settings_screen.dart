import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/models/app_settings.dart';
import '../../shell/presentation/app_shell.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const _version = '0.1.0';
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(stringsProvider);
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            TabHeader(title: strings.settingsTitle),
            _SectionCard(
              children: [
                _SectionTitle(strings.settingsAppearance),
                const SizedBox(height: 8),
                SegmentedButton<ThemePreference>(
                  segments: [
                    for (final preference in ThemePreference.values)
                      ButtonSegment(
                        value: preference,
                        icon: Icon(_themeIcon(preference)),
                        label: Text(
                          _themeLabel(strings, preference),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                  selected: {settings.theme},
                  showSelectedIcon: false,
                  onSelectionChanged: (value) {
                    ref.read(settingsProvider.notifier).setTheme(value.first);
                  },
                ),
                const Divider(),
                const SizedBox(height: 8),
                _SectionTitle(strings.settingsLanguage),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'ru', label: Text(strings.languageRu)),
                    ButtonSegment(value: 'en', label: Text(strings.languageEn)),
                  ],
                  selected: {settings.languageCode},
                  onSelectionChanged: (value) {
                    ref
                        .read(settingsProvider.notifier)
                        .setLanguage(value.first);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SectionCard(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.alarm),
                  title: Text(strings.settingsExactAlarms),
                  subtitle: Text(strings.settingsExactAlarmsBody),
                  trailing: TextButton(
                    onPressed: () => _requestAlarms(context, ref, strings),
                    child: Text(strings.settingsExactAlarmsAction),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SectionCard(
              children: [
                _SectionTitle(strings.settingsData),
                const SizedBox(height: 4),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  enabled: !_busy,
                  leading: _busy
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Icon(Icons.archive_outlined),
                  title: Text(strings.settingsExport),
                  subtitle: Text(strings.settingsExportBody),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: scheme.onSurfaceVariant,
                  ),
                  onTap: _busy ? null : () => _exportArchive(strings),
                ),
                const Divider(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  enabled: !_busy,
                  leading: const Icon(Icons.unarchive_outlined),
                  title: Text(strings.settingsImport),
                  subtitle: Text(strings.settingsImportBody),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: scheme.onSurfaceVariant,
                  ),
                  onTap: _busy ? null : () => _importArchive(strings),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SectionCard(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: Text(strings.settingsAi),
                  subtitle: Text(strings.settingsAiSoon),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: scheme.onSurfaceVariant,
                  ),
                  onTap: () => showSoon(context, strings),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SectionCard(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.info_outline),
                  title: Text(strings.settingsAbout),
                  subtitle: Text(strings.aboutBody),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.settingsVersion(_version),
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _themeLabel(AppStrings strings, ThemePreference preference) =>
      switch (preference) {
        ThemePreference.system => strings.themeSystem,
        ThemePreference.light => strings.themeLight,
        ThemePreference.dark => strings.themeDark,
      };

  IconData _themeIcon(ThemePreference preference) => switch (preference) {
    ThemePreference.system => Icons.brightness_auto,
    ThemePreference.light => Icons.light_mode_outlined,
    ThemePreference.dark => Icons.dark_mode_outlined,
  };

  Future<void> _exportArchive(AppStrings strings) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final bytes = await ref.read(backupServiceProvider).exportArchive();
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final uri = await FilePicker.saveFile(
        fileName: 'hime-backup-$stamp.zip',
        bytes: bytes,
        mimeType: 'application/zip',
        dialogTitle: strings.settingsExport,
      );
      if (uri == null) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.archiveExported)));
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.archiveExportError)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importArchive(AppStrings strings) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: strings.settingsImport,
        type: FileType.custom,
        allowedExtensions: const ['zip'],
      );
      if (picked == null) return;
      if (!mounted) return;
      setState(() => _busy = false);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.archiveImportTitle),
          content: Text(strings.archiveImportBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(strings.archiveConfirm),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      if (mounted) setState(() => _busy = true);
      final bytes = await picked.readAsBytes();
      await ref.read(backupServiceProvider).restoreArchive(bytes);
      ref.invalidate(dataSearchProvider);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.archiveImported)));
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.archiveImportError)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestAlarms(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
  ) async {
    final scheduler = ref.read(reminderSchedulerProvider);
    await scheduler.requestPermissions();
    final exact = await scheduler.canScheduleExact();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            exact ? strings.exactAlarmsGranted : strings.exactAlarmsUnavailable,
          ),
        ),
      );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    );
  }
}
