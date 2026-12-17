import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../app/providers.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/models/app_settings.dart';
import '../../../core/models/data_item.dart';
import '../../../core/services/data_import_service.dart';
import '../../shell/presentation/app_shell.dart';
import 'data_type_visuals.dart';

class DataScreen extends ConsumerStatefulWidget {
  const DataScreen({super.key});

  @override
  ConsumerState<DataScreen> createState() => _DataScreenState();
}

class _DataScreenState extends ConsumerState<DataScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _selectedTag;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(stringsProvider);
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final isGrid = settings.dataView == DataViewMode.grid;
    final scheme = Theme.of(context).colorScheme;

    final itemsAsync = _query.isEmpty
        ? ref.watch(dataItemsProvider).whenData((items) => items)
        : ref.watch(dataSearchProvider(_query));
    final allItems = ref.watch(dataItemsProvider).value ?? const <DataItem>[];
    final allTags = <String>{for (final item in allItems) ...item.tags}.toList()
      ..sort();
    final activeTag = _selectedTag != null && allTags.contains(_selectedTag)
        ? _selectedTag
        : null;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(strings),
        tooltip: strings.addData,
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          children: [
            TabHeader(
              title: strings.dataTitle,
              actions: [
                IconButton(
                  tooltip: strings.dataImport,
                  icon: const Icon(Icons.file_upload_outlined),
                  onPressed: () => _openImport(strings),
                ),
                IconButton(
                  tooltip: isGrid ? strings.dataViewList : strings.dataViewGrid,
                  icon: Icon(
                    isGrid
                        ? Icons.view_list_outlined
                        : Icons.grid_view_outlined,
                  ),
                  onPressed: () {
                    ref
                        .read(settingsProvider.notifier)
                        .setDataView(
                          isGrid ? DataViewMode.list : DataViewMode.grid,
                        );
                  },
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: TextField(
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
                textInputAction: TextInputAction.search,
                onSubmitted: (value) {
                  setState(() => _query = value.trim());
                },
                onChanged: (value) {
                  if (value.trim().isEmpty && _query.isNotEmpty) {
                    setState(() => _query = '');
                  }
                },
              ),
            ),
            if (allTags.isNotEmpty)
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(strings.dataFilterAll),
                        selected: activeTag == null,
                        onSelected: (_) => setState(() => _selectedTag = null),
                      ),
                    ),
                    for (final tag in allTags)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text('#$tag'),
                          selected: activeTag == tag,
                          onSelected: (_) => setState(
                            () => _selectedTag = activeTag == tag ? null : tag,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: itemsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 40),
                      const SizedBox(height: 8),
                      Text(strings.errorTitle),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () {
                          if (_query.isEmpty) {
                            ref.invalidate(dataItemsProvider);
                          } else {
                            ref.invalidate(dataSearchProvider(_query));
                          }
                        },
                        child: Text(strings.retry),
                      ),
                    ],
                  ),
                ),
                data: (items) {
                  final visible = activeTag == null
                      ? items
                      : items
                            .where((item) => item.tags.contains(activeTag))
                            .toList();
                  if (visible.isEmpty) {
                    final isEmptyLibrary = _query.isEmpty && activeTag == null;
                    return _DataEmpty(
                      title: isEmptyLibrary
                          ? strings.dataEmptyTitle
                          : strings.dataNothingFound,
                      body: isEmptyLibrary ? strings.dataEmptyBody : null,
                    );
                  }
                  return isGrid
                      ? GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 1.0,
                              ),
                          itemCount: visible.length,
                          itemBuilder: (context, index) {
                            final item = visible[index];
                            return _DataGridCard(
                              item: item,
                              strings: strings,
                              onOpen: () => _openEditor(strings, item: item),
                              onDelete: () => _deleteData(item, strings),
                            );
                          },
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.only(bottom: 96),
                          itemCount: visible.length,
                          separatorBuilder: (context, index) => Padding(
                            padding: const EdgeInsets.only(left: 76),
                            child: Divider(
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                          itemBuilder: (context, index) {
                            final item = visible[index];
                            return _DataListTile(
                              item: item,
                              strings: strings,
                              onOpen: () => _openEditor(strings, item: item),
                              onDelete: () => _deleteData(item, strings),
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

  Future<void> _openImport(AppStrings strings) async {
    final outcome = await showModalBottomSheet<_ImportOutcome>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _ImportSheet(strings: strings),
    );
    if (outcome == null) return;
    ref.invalidate(dataSearchProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(strings.importDone(outcome.entries, outcome.skipped)),
        ),
      );
  }

  Future<void> _openEditor(AppStrings strings, {DataItem? item}) async {
    final draft = await showModalBottomSheet<_DataDraft>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _DataEditorSheet(strings: strings, initial: item),
    );
    if (draft == null) return;

    final repo = ref.read(dataRepositoryProvider);
    try {
      if (item == null) {
        await repo.add(
          type: draft.type,
          title: draft.title,
          description: draft.description,
          content: draft.content,
          sourceUrl: draft.sourceUrl,
          filePath: draft.filePath,
          tags: draft.tags,
        );
      } else {
        await repo.update(
          DataItem(
            id: item.id,
            type: item.type,
            title: draft.title,
            description: draft.description,
            content: draft.content,
            sourceUrl: draft.sourceUrl,
            filePath: draft.filePath,
            tags: draft.tags,
            createdAt: item.createdAt,
            updatedAt: DateTime.now(),
          ),
        );
        if (item.filePath != null && item.filePath != draft.filePath) {
          await ref.read(attachmentStoreProvider).delete(item.filePath);
        }
      }
      ref.invalidate(dataSearchProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.dataSaved)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.dataSaveError)));
    }
  }

  Future<void> _deleteData(DataItem item, AppStrings strings) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.deleteDataTitle),
        content: Text(strings.deleteDataBody),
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
    await ref.read(dataRepositoryProvider).delete(item.id);
    await ref.read(attachmentStoreProvider).delete(item.filePath);
    ref.invalidate(dataSearchProvider);
  }
}

class _DataEmpty extends StatelessWidget {
  const _DataEmpty({required this.title, this.body});

  final String title;
  final String? body;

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
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Icon(
                Icons.folder_open_outlined,
                size: 38,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant, height: 1.4),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DataListTile extends StatelessWidget {
  const _DataListTile({
    required this.item,
    required this.strings,
    required this.onOpen,
    required this.onDelete,
  });

  final DataItem item;
  final AppStrings strings;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final preview = item.description ?? item.content ?? item.sourceUrl ?? '';

    return ListTile(
      onTap: onOpen,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(dataTypeIcon(item.type), color: scheme.primary),
      ),
      title: Text(
        item.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            preview.isEmpty ? dataTypeLabel(strings, item.type) : preview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (item.tags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                item.tags.map((tag) => '#$tag').join(' '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.primary,
                ),
              ),
            ),
        ],
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'delete') onDelete();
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
    );
  }
}

class _DataGridCard extends StatelessWidget {
  const _DataGridCard({
    required this.item,
    required this.strings,
    required this.onOpen,
    required this.onDelete,
  });

  final DataItem item;
  final AppStrings strings;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final preview = item.description ?? item.content ?? item.sourceUrl ?? '';

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        onLongPress: onDelete,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    dataTypeIcon(item.type),
                    color: scheme.primary,
                    size: 22,
                  ),
                  const Spacer(),
                  Icon(Icons.more_horiz, size: 18, color: scheme.outline),
                ],
              ),
              const Spacer(),
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                preview.isEmpty ? dataTypeLabel(strings, item.type) : preview,
                maxLines: item.tags.isEmpty ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                  height: 1.3,
                ),
              ),
              if (item.tags.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  item.tags.map((tag) => '#$tag').join(' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ImportOutcome {
  const _ImportOutcome({required this.entries, required this.skipped});

  final int entries;
  final int skipped;
}

class _ImportSheet extends ConsumerStatefulWidget {
  const _ImportSheet({required this.strings});

  final AppStrings strings;

  @override
  ConsumerState<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends ConsumerState<_ImportSheet> {
  final _titleController = TextEditingController();
  final _textController = TextEditingController();
  bool _pasteMode = false;
  bool _busy = false;
  String? _error;
  DataType _pasteType = DataType.list;

  @override
  void dispose() {
    _titleController.dispose();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _importFile() async {
    if (_busy) return;
    final strings = widget.strings;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: strings.importFile,
        type: FileType.custom,
        allowedExtensions: DataImportService.supportedExtensions,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: true);
      final result = DataImportService.parseFile(
        fileName: picked.name,
        rawText: text,
      );
      await ref
          .read(dataRepositoryProvider)
          .add(type: result.type, title: result.title, content: result.content);
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop(_ImportOutcome(entries: result.entries, skipped: result.skipped));
    } on FormatException {
      if (mounted) setState(() => _error = strings.importError);
    } catch (_) {
      if (mounted) setState(() => _error = strings.importError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
        dialogTitle: strings.importAnki,
        type: FileType.custom,
        allowedExtensions: const ['apkg'],
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final result = DataImportService.parseApkg(
        fileName: picked.name,
        bytes: bytes,
      );
      await _saveAndClose(result);
    } on FormatException {
      if (mounted) setState(() => _error = strings.importError);
    } catch (_) {
      if (mounted) setState(() => _error = strings.importError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveAndClose(ImportResult result) async {
    await ref
        .read(dataRepositoryProvider)
        .add(type: result.type, title: result.title, content: result.content);
    if (!mounted) return;
    Navigator.of(context)
        .pop(_ImportOutcome(entries: result.entries, skipped: result.skipped));
  }

  Future<void> _submitPaste() async {
    if (_busy) return;
    final strings = widget.strings;
    final title = _titleController.text.trim();
    final text = _textController.text;
    if (title.isEmpty) {
      setState(() => _error = strings.nameRequired);
      return;
    }
    if (text.trim().isEmpty) {
      setState(() => _error = strings.importEmptyText);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = DataImportService.parseText(
        type: _pasteType,
        title: title,
        rawText: text,
      );
      await ref
          .read(dataRepositoryProvider)
          .add(type: result.type, title: result.title, content: result.content);
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop(_ImportOutcome(entries: result.entries, skipped: result.skipped));
    } on FormatException {
      if (mounted) setState(() => _error = strings.importError);
    } catch (_) {
      if (mounted) setState(() => _error = strings.importError);
    } finally {
      if (mounted) setState(() => _busy = false);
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
      child: _pasteMode
          ? _buildPasteForm(strings, scheme)
          : _buildChooser(strings, scheme),
    );
  }

  Widget _buildChooser(AppStrings strings, ColorScheme scheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.dataImport,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          enabled: !_busy,
          leading: const Icon(Icons.file_open_outlined),
          title: Text(strings.importFile),
          subtitle: Text(strings.importFileBody),
          trailing: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          onTap: _busy ? null : _importFile,
        ),
        const Divider(height: 4),
        ListTile(
          contentPadding: EdgeInsets.zero,
          enabled: !_busy,
          leading: const Icon(Icons.note_add_outlined),
          title: Text(strings.importPaste),
          subtitle: Text(strings.importPasteBody),
          trailing: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          onTap: _busy
              ? null
              : () => setState(() {
                  _pasteMode = true;
                  _error = null;
                }),
        ),
        const Divider(height: 4),
        ListTile(
          contentPadding: EdgeInsets.zero,
          enabled: !_busy,
          leading: const Icon(Icons.style_outlined),
          title: Text(strings.importAnki),
          subtitle: Text(strings.importAnkiBody),
          trailing: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          onTap: _busy ? null : _importAnki,
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: scheme.error, fontSize: 12.5)),
        ],
      ],
    );
  }

  Widget _buildPasteForm(AppStrings strings, ColorScheme scheme) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: strings.back,
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _pasteMode = false;
                        _error = null;
                      }),
                icon: const Icon(Icons.arrow_back),
              ),
              const SizedBox(width: 4),
              Text(
                strings.importPaste,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<DataType>(
            initialValue: _pasteType,
            decoration: InputDecoration(labelText: strings.dataType),
            items: [
              for (final type in DataImportService.pasteTypes)
                DropdownMenuItem(
                  value: type,
                  child: Row(
                    children: [
                      Icon(dataTypeIcon(type), size: 18),
                      const SizedBox(width: 8),
                      Text(dataTypeLabel(strings, type)),
                    ],
                  ),
                ),
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) setState(() => _pasteType = value);
                  },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _titleController,
            maxLength: 120,
            decoration: InputDecoration(
              labelText: strings.dataTitleField,
              counterText: '',
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _textController,
            maxLines: 8,
            minLines: 5,
            decoration: InputDecoration(
              labelText: strings.importTextHint,
              alignLabelWithHint: true,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: TextStyle(color: scheme.error, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              TextButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: Text(strings.cancel),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _busy ? null : _submitPaste,
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(strings.dataImport),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DataDraft {
  const _DataDraft({
    required this.type,
    required this.title,
    this.description,
    this.content,
    this.sourceUrl,
    this.filePath,
    this.tags = const [],
  });

  final DataType type;
  final String title;
  final String? description;
  final String? content;
  final String? sourceUrl;
  final String? filePath;
  final List<String> tags;
}

class _DataEditorSheet extends ConsumerStatefulWidget {
  const _DataEditorSheet({required this.strings, this.initial});

  final AppStrings strings;
  final DataItem? initial;

  @override
  ConsumerState<_DataEditorSheet> createState() => _DataEditorSheetState();
}

class _DataEditorSheetState extends ConsumerState<_DataEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _contentController;
  late final TextEditingController _urlController;
  late final TextEditingController _tagsController;
  late DataType _type;
  String? _filePath;
  String? _newFilePath;
  int? _fileSize;
  String? _titleError;
  String? _fileError;
  bool _picking = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _type = initial?.type ?? DataType.note;
    _titleController = TextEditingController(text: initial?.title ?? '');
    _descriptionController = TextEditingController(
      text: initial?.description ?? '',
    );
    _contentController = TextEditingController(text: initial?.content ?? '');
    _urlController = TextEditingController(text: initial?.sourceUrl ?? '');
    _tagsController = TextEditingController(
      text: initial?.tags.join(', ') ?? '',
    );
    _filePath = initial?.filePath;
    if (_filePath != null) {
      unawaited(_loadFileSize(_filePath));
    }
  }

  @override
  void dispose() {
    if (!_saved && _newFilePath != null) {
      final store = ref.read(attachmentStoreProvider);
      unawaited(store.delete(_newFilePath));
    }
    _titleController.dispose();
    _descriptionController.dispose();
    _contentController.dispose();
    _urlController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  Future<void> _loadFileSize(String? path) async {
    final size = await ref.read(attachmentStoreProvider).fileSize(path);
    if (!mounted) return;
    setState(() => _fileSize = size);
  }

  Future<void> _pickFile() async {
    if (_picking) return;
    final strings = widget.strings;
    setState(() {
      _picking = true;
      _fileError = null;
    });
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: strings.dataFilePick,
      );
      if (picked == null) return;
      final store = ref.read(attachmentStoreProvider);
      final target = await store.importStream(
        picked.xFile.openRead(),
        fileName: picked.name,
      );
      if (!mounted) {
        unawaited(store.delete(target));
        return;
      }
      final previousNew = _newFilePath;
      setState(() {
        _newFilePath = target;
        _filePath = target;
        _fileSize = null;
        if (_titleController.text.trim().isEmpty) {
          _titleController.text = p.basenameWithoutExtension(picked.name);
        }
      });
      if (previousNew != null) unawaited(store.delete(previousNew));
      unawaited(_loadFileSize(target));
    } catch (_) {
      if (mounted) setState(() => _fileError = strings.dataSaveError);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _removeFile() {
    final store = ref.read(attachmentStoreProvider);
    final newPath = _newFilePath;
    setState(() {
      _filePath = null;
      _newFilePath = null;
      _fileSize = null;
      _fileError = null;
    });
    if (newPath != null) unawaited(store.delete(newPath));
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final scheme = Theme.of(context).colorScheme;
    final isEditing = widget.initial != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEditing ? strings.dataEditTitle : strings.addData,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<DataType>(
              initialValue: _type,
              decoration: InputDecoration(labelText: strings.dataType),
              items: [
                for (final type in DataType.values)
                  DropdownMenuItem(
                    value: type,
                    child: Row(
                      children: [
                        Icon(dataTypeIcon(type), size: 18),
                        const SizedBox(width: 8),
                        Text(dataTypeLabel(strings, type)),
                      ],
                    ),
                  ),
              ],
              onChanged: isEditing
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() {
                          _type = value;
                          _titleError = null;
                          _fileError = null;
                        });
                      }
                    },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleController,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: '${strings.dataTitleField} *',
                errorText: _titleError,
                counterText: '',
              ),
              onChanged: (_) {
                if (_titleError != null) setState(() => _titleError = null);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descriptionController,
              maxLength: 200,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: strings.dataDescription,
                hintText: strings.dataDescriptionHint,
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _tagsController,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: strings.dataTags,
                hintText: strings.dataTagsHint,
                counterText: '',
                prefixIcon: const Icon(Icons.tag, size: 20),
              ),
            ),
            const SizedBox(height: 10),
            if (_type == DataType.link)
              TextField(
                controller: _urlController,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: strings.dataUrl,
                  hintText: 'https://',
                ),
              )
            else if (_type == DataType.file)
              _buildFileSection(strings, scheme)
            else
              TextField(
                controller: _contentController,
                maxLines: 6,
                minLines: 3,
                decoration: InputDecoration(
                  labelText: strings.dataContent,
                  alignLabelWithHint: true,
                ),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(strings.cancel),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _picking ? null : _submit,
                  child: Text(strings.save),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileSection(AppStrings strings, ColorScheme scheme) {
    final path = _filePath;
    final exists = path != null && File(path).existsSync();
    final fileName = path == null ? null : _displayName(path);
    final sizeText = _fileSize == null
        ? ''
        : strings.formatFileSize(_fileSize!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.attach_file, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      !exists
                          ? strings.dataFileMissing
                          : (fileName ?? strings.dataFileMissing),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (exists && sizeText.isNotEmpty)
                      Text(
                        sizeText,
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
        ),
        if (_fileError != null) ...[
          const SizedBox(height: 4),
          Text(
            _fileError!,
            style: TextStyle(color: scheme.error, fontSize: 12),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: _picking ? null : _pickFile,
              icon: _picking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.folder_open, size: 18),
              label: Text(
                path == null ? strings.dataFilePick : strings.dataFileReplace,
              ),
            ),
            if (path != null)
              TextButton(
                onPressed: _picking ? null : _removeFile,
                child: Text(strings.dataFileRemove),
              ),
          ],
        ),
      ],
    );
  }

  static String _displayName(String path) {
    final base = p.basename(path);
    // Снимаем uuid-префикс, добавленный хранилищем вложений.
    final match = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}_',
    ).firstMatch(base);
    return match == null ? base : base.substring(match.end);
  }

  void _submit() {
    final strings = widget.strings;
    final title = _titleController.text.trim();
    final missingFile = _type == DataType.file && _filePath == null;

    setState(() {
      _titleError = title.isEmpty ? strings.nameRequired : null;
      _fileError = missingFile ? strings.dataFileMissing : null;
    });
    if (title.isEmpty || missingFile) return;

    _saved = true;
    Navigator.of(context).pop(
      _DataDraft(
        type: _type,
        title: title,
        description: _clean(_descriptionController.text),
        content: _type == DataType.link || _type == DataType.file
            ? null
            : _clean(_contentController.text),
        sourceUrl: _type == DataType.link ? _clean(_urlController.text) : null,
        filePath: _type == DataType.file ? _filePath : null,
        tags: _parseTags(_tagsController.text),
      ),
    );
  }

  static List<String> _parseTags(String raw) => raw
      .split(',')
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toList();

  static String? _clean(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
