import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/models/data_item.dart';
import '../../../core/models/repetition.dart';
import '../../../core/services/data_import_service.dart';

/// Панель контейнера повторения и карточка текущей сессии над лентой чата.
class RepetitionPanel extends ConsumerStatefulWidget {
  const RepetitionPanel({
    super.key,
    required this.chatId,
    required this.chatTitle,
  });

  final String chatId;
  final String chatTitle;

  @override
  ConsumerState<RepetitionPanel> createState() => _RepetitionPanelState();
}

class _RepetitionPanelState extends ConsumerState<RepetitionPanel> {
  List<RepeatItem>? _session;
  int _sessionIndex = 0;
  int _sessionReviewed = 0;
  bool _revealed = false;
  bool _busy = false;

  AppStrings get _strings => ref.read(stringsProvider);

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _startSession(RepetitionContainer container) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final items = await ref
          .read(repetitionRepositoryProvider)
          .dueItems(container.dataItemId, limit: container.dailyLimit);
      if (!mounted) return;
      if (items.isEmpty) {
        _showSnack(_strings.repetitionNothingDue);
        return;
      }
      setState(() {
        _session = items;
        _sessionIndex = 0;
        _sessionReviewed = 0;
        _revealed = false;
      });
    } catch (_) {
      _showSnack(_strings.errorTitle);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rate(RepeatItem item, RepeatRating rating) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(repetitionRepositoryProvider).review(item.id, rating);
      if (!mounted) return;
      setState(() {
        _sessionReviewed++;
        _sessionIndex++;
        _revealed = false;
      });
    } catch (_) {
      _showSnack(_strings.errorTitle);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createContainer() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final repRepo = ref.read(repetitionRepositoryProvider);
      final dataRepo = ref.read(dataRepositoryProvider);
      final itemId = await repRepo.createContainer(title: widget.chatTitle);
      final item = await dataRepo.getById(itemId);
      if (item != null) {
        await dataRepo.attachToChat(chatId: widget.chatId, item: item);
      }
    } catch (_) {
      _showSnack(_strings.errorTitle);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickExisting() async {
    final strings = _strings;
    final item = await showModalBottomSheet<DataItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _PickContainerSheet(strings: strings),
    );
    if (item == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final repRepo = ref.read(repetitionRepositoryProvider);
      final dataRepo = ref.read(dataRepositoryProvider);
      await dataRepo.attachToChat(chatId: widget.chatId, item: item);
      await repRepo.ensureContainer(item.id);
    } catch (_) {
      _showSnack(strings.errorTitle);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSettings(
    RepetitionContainer container,
    String title,
  ) async {
    final strings = _strings;
    final action = await showModalBottomSheet<_SettingsAction>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _RepetitionSettingsSheet(
        container: container,
        title: title,
        strings: strings,
      ),
    );
    if (!mounted || action == null) return;
    _showSnack(
      action == _SettingsAction.saved
          ? strings.repetitionSettingsSaved
          : strings.repetitionResetDone,
    );
  }

  Future<void> _openAddCards(RepetitionContainer container) async {
    final strings = _strings;
    final added = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) =>
          _AddCardsSheet(containerId: container.dataItemId, strings: strings),
    );
    if (!mounted || added == null) return;
    _showSnack(
      added > 0
          ? strings.repetitionCardsAdded(added)
          : strings.repetitionCardsNothingAdded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(stringsProvider);
    final containerAsync = ref.watch(
      repetitionContainerProvider(widget.chatId),
    );
    final container = containerAsync.value;

    if (container == null) {
      if (containerAsync.isLoading) {
        return const SizedBox.shrink();
      }
      return _buildNoContainer(strings);
    }

    final items = ref.watch(repeatItemsProvider(container.dataItemId)).value;
    final allData = ref.watch(dataItemsProvider).value ?? const <DataItem>[];
    DataItem? dataItem;
    for (final item in allData) {
      if (item.id == container.dataItemId) {
        dataItem = item;
        break;
      }
    }
    final title = dataItem?.title ?? widget.chatTitle;
    final session = _session;

    if (session != null) {
      return _buildSession(context, container, strings);
    }

    final list = items ?? const <RepeatItem>[];
    final now = DateTime.now();
    final due = list.where((item) => !item.dueAt.isAfter(now)).length;
    final learned = list
        .where((item) => item.state == RepeatState.learned)
        .length;
    final scheme = Theme.of(context).colorScheme;
    final schedule = container.scheduling == RepetitionScheduling.srs
        ? strings.repetitionSrs
        : strings.repetitionEveryDays(container.manualIntervalDays);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.repeat, color: scheme.primary, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '$schedule · ${strings.repetitionLimitShort(container.dailyLimit)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: strings.repetitionSettings,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.settings_outlined, size: 20),
                onPressed: () => _openSettings(container, title),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            strings.repetitionStats(list.length, due, learned),
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: due > 0 && !_busy
                      ? () => _startSession(container)
                      : null,
                  icon: const Icon(Icons.play_arrow_rounded, size: 19),
                  label: Text(
                    due > 0
                        ? '${strings.repetitionStart} ($due)'
                        : strings.repetitionStart,
                  ),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _openAddCards(container),
                icon: const Icon(Icons.add, size: 18),
                label: Text(strings.repetitionAddCards),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          if (list.isEmpty) ...[
            const SizedBox(height: 8),
            Text(
              strings.repetitionNoCards,
              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNoContainer(AppStrings strings) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.repeat, color: scheme.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.repetitionNoContainer,
                  style: TextStyle(color: scheme.onSurfaceVariant, height: 1.3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : _createContainer,
                icon: const Icon(Icons.add, size: 18),
                label: Text(strings.repetitionCreateContainer),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pickExisting,
                icon: const Icon(Icons.library_books_outlined, size: 18),
                label: Text(strings.repetitionPickExisting),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSession(
    BuildContext context,
    RepetitionContainer container,
    AppStrings strings,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final session = _session!;
    final finished = _sessionIndex >= session.length;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
      ),
      child: finished
          ? Row(
              children: [
                Icon(Icons.check_circle, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    strings.repetitionSessionDone(_sessionReviewed),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () => setState(() => _session = null),
                  child: Text(strings.repetitionClose),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      strings.repetitionProgressOf(
                        _sessionIndex + 1,
                        session.length,
                      ),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: strings.repetitionClose,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.expand_more, size: 22),
                      onPressed: () => setState(() => _session = null),
                    ),
                  ],
                ),
                Text(
                  session[_sessionIndex].front,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
                ),
                const SizedBox(height: 10),
                if (!_revealed)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => setState(() => _revealed = true),
                      child: Text(strings.repetitionShowAnswer),
                    ),
                  )
                else ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.surface.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      session[_sessionIndex].back,
                      style: const TextStyle(fontSize: 16, height: 1.3),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (container.scheduling == RepetitionScheduling.manual)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _rate(
                                session[_sessionIndex],
                                RepeatRating.good,
                              ),
                        child: Text(strings.repetitionReviewed),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => _rate(
                                  session[_sessionIndex],
                                  RepeatRating.again,
                                ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: scheme.error,
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(strings.repetitionReviewAgain),
                        ),
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => _rate(
                                  session[_sessionIndex],
                                  RepeatRating.hard,
                                ),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(strings.repetitionReviewHard),
                        ),
                        FilledButton.tonal(
                          onPressed: _busy
                              ? null
                              : () => _rate(
                                  session[_sessionIndex],
                                  RepeatRating.good,
                                ),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(strings.repetitionReviewGood),
                        ),
                        FilledButton(
                          onPressed: _busy
                              ? null
                              : () => _rate(
                                  session[_sessionIndex],
                                  RepeatRating.easy,
                                ),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(strings.repetitionReviewEasy),
                        ),
                      ],
                    ),
                ],
              ],
            ),
    );
  }
}

enum _SettingsAction { saved, reset }

class _RepetitionSettingsSheet extends ConsumerStatefulWidget {
  const _RepetitionSettingsSheet({
    required this.container,
    required this.title,
    required this.strings,
  });

  final RepetitionContainer container;
  final String title;
  final AppStrings strings;

  @override
  ConsumerState<_RepetitionSettingsSheet> createState() =>
      _RepetitionSettingsSheetState();
}

class _RepetitionSettingsSheetState
    extends ConsumerState<_RepetitionSettingsSheet> {
  late RepetitionScheduling _scheduling = widget.container.scheduling;
  late final _daysController = TextEditingController(
    text: '${widget.container.manualIntervalDays}',
  );
  late final _limitController = TextEditingController(
    text: '${widget.container.dailyLimit}',
  );
  String? _daysError;
  String? _limitError;
  bool _busy = false;

  @override
  void dispose() {
    _daysController.dispose();
    _limitController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final strings = widget.strings;
    final days = int.tryParse(_daysController.text.trim());
    if (days == null || days < 1 || days > 3650) {
      setState(() => _daysError = strings.repetitionInvalidDays);
      return;
    }
    final limit = int.tryParse(_limitController.text.trim());
    if (limit == null || limit < 1 || limit > 500) {
      setState(() => _limitError = strings.repetitionInvalidLimit);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(repetitionRepositoryProvider)
          .updateSettings(
            dataItemId: widget.container.dataItemId,
            scheduling: _scheduling,
            manualIntervalDays: days,
            dailyLimit: limit,
          );
      if (!mounted) return;
      Navigator.of(context).pop(_SettingsAction.saved);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.errorTitle)));
    }
  }

  Future<void> _reset() async {
    if (_busy) return;
    final strings = widget.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.repetitionResetTitle),
        content: Text(strings.repetitionResetBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.repetitionReset),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(repetitionRepositoryProvider)
          .resetProgress(widget.container.dataItemId);
      if (!mounted) return;
      Navigator.of(context).pop(_SettingsAction.reset);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.errorTitle)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.repetitionSettings,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              widget.title,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
            const SizedBox(height: 16),
            Text(
              strings.repetitionScheduling,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            SegmentedButton<RepetitionScheduling>(
              segments: [
                ButtonSegment(
                  value: RepetitionScheduling.srs,
                  label: Text(strings.repetitionSrs),
                ),
                ButtonSegment(
                  value: RepetitionScheduling.manual,
                  label: Text(strings.repetitionManual),
                ),
              ],
              selected: {_scheduling},
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12.5)),
              ),
              onSelectionChanged: (selection) {
                setState(() {
                  _scheduling = selection.first;
                  _daysError = null;
                });
              },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _daysController,
              enabled: _scheduling == RepetitionScheduling.manual,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: strings.repetitionManualDays,
                errorText: _daysError,
              ),
              onChanged: (_) {
                if (_daysError != null) setState(() => _daysError = null);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _limitController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: strings.repetitionDailyLimit,
                errorText: _limitError,
              ),
              onChanged: (_) {
                if (_limitError != null) setState(() => _limitError = null);
              },
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(strings.save),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: _busy ? null : _reset,
                style: TextButton.styleFrom(foregroundColor: scheme.error),
                icon: const Icon(Icons.restart_alt, size: 18),
                label: Text(strings.repetitionReset),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddCardsSheet extends ConsumerStatefulWidget {
  const _AddCardsSheet({required this.containerId, required this.strings});

  final String containerId;
  final AppStrings strings;

  @override
  ConsumerState<_AddCardsSheet> createState() => _AddCardsSheetState();
}

class _AddCardsSheetState extends ConsumerState<_AddCardsSheet> {
  final _textController = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _submitText() async {
    if (_busy) return;
    final strings = widget.strings;
    final pairs = DataImportService.parsePairs(_textController.text);
    if (pairs.isEmpty) {
      setState(() => _error = strings.repetitionBadText);
      return;
    }
    await _addPairs(pairs);
  }

  Future<void> _importAnki() async {
    if (_busy) return;
    final strings = widget.strings;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: strings.repetitionImportAnki,
        type: FileType.custom,
        allowedExtensions: const ['apkg'],
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final result = DataImportService.parseApkg(
        fileName: picked.name,
        bytes: bytes,
      );
      final pairs = result.pairs.isNotEmpty
          ? result.pairs
          : DataImportService.parsePairs(result.content);
      if (pairs.isEmpty) {
        if (mounted) setState(() => _error = strings.importError);
        return;
      }
      await _addPairs(pairs);
    } on FormatException {
      if (mounted) setState(() => _error = strings.importError);
    } catch (_) {
      if (mounted) setState(() => _error = strings.importError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addPairs(List<(String, String)> pairs) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final added = await ref
          .read(repetitionRepositoryProvider)
          .addPairs(widget.containerId, pairs);
      if (!mounted) return;
      Navigator.of(context).pop(added);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = widget.strings.errorTitle;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.repetitionAddCards,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              strings.repetitionAddCardsHint,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _textController,
              minLines: 4,
              maxLines: 8,
              decoration: InputDecoration(
                hintText: strings.repetitionAddCardsExample,
                errorText: _error,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : _submitText,
                    child: Text(strings.addData),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _importAnki,
                    icon: const Icon(Icons.file_upload_outlined, size: 17),
                    label: Text(
                      'Anki (.apkg)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PickContainerSheet extends ConsumerWidget {
  const _PickContainerSheet({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final itemsAsync = ref.watch(dataItemsProvider);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.6,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.repetitionPickExisting,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: itemsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(child: Text(strings.errorTitle)),
                data: (items) {
                  final cards = items
                      .where((item) => item.type == DataType.card)
                      .toList();
                  if (cards.isEmpty) {
                    return Center(
                      child: Text(
                        strings.repetitionPickEmpty,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: cards.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: scheme.outlineVariant.withValues(alpha: 0.3),
                    ),
                    itemBuilder: (context, index) {
                      final item = cards[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.style_outlined,
                          color: scheme.primary,
                        ),
                        title: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: item.description == null
                            ? null
                            : Text(
                                item.description!,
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
