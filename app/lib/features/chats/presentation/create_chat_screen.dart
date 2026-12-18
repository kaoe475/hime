import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/models/chat_mode.dart';
import '../../../core/models/message.dart';
import '../../../core/models/repetition.dart';
import '../../../core/models/schedule_time.dart';
import '../../../core/services/data_import_service.dart';
import 'mode_visuals.dart';

class CreateChatScreen extends ConsumerStatefulWidget {
  const CreateChatScreen({super.key});

  @override
  ConsumerState<CreateChatScreen> createState() => _CreateChatScreenState();
}

class _CreateChatScreenState extends ConsumerState<CreateChatScreen> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _actionController = TextEditingController();
  final _timeController = TextEditingController(text: '20:00');
  final _materialsController = TextEditingController();
  final _manualDaysController = TextEditingController(text: '1');
  final _dailyLimitController = TextEditingController(text: '20');

  int _step = 0;
  String? _avatarPath;
  bool _avatarOwned = false;
  bool _created = false;
  ChatMode _mode = ChatMode.schedule;
  late final Set<int> _weekdays = {DateTime.now().weekday};
  bool _oneOff = false;
  DateTime? _date;
  String? _nameError;
  String? _timeError;
  String? _dayError;
  String? _dateError;
  String? _materialsError;
  String? _manualDaysError;
  String? _limitError;
  RepetitionScheduling _repetitionScheduling = RepetitionScheduling.srs;
  bool _saving = false;

  static const _totalSteps = 3;

  AppStrings get _strings => ref.read(stringsProvider);

  bool get _isDirty =>
      _nameController.text.trim().isNotEmpty ||
      _descriptionController.text.trim().isNotEmpty ||
      _avatarPath != null ||
      _mode != ChatMode.schedule ||
      _weekdays.length != 1 ||
      _oneOff ||
      _date != null ||
      _actionController.text.trim().isNotEmpty ||
      _materialsController.text.trim().isNotEmpty ||
      _repetitionScheduling != RepetitionScheduling.srs ||
      _manualDaysController.text.trim() != '1' ||
      _dailyLimitController.text.trim() != '20';

  @override
  void dispose() {
    if (_avatarOwned && !_created && _avatarPath != null) {
      final path = _avatarPath!;
      unawaited(File(path).delete().then((_) {}, onError: (_) {}));
    }
    _nameController.dispose();
    _descriptionController.dispose();
    _actionController.dispose();
    _timeController.dispose();
    _materialsController.dispose();
    _manualDaysController.dispose();
    _dailyLimitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(stringsProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _handleBack,
          ),
          title: Text(_titleForStep(strings)),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  strings.stepOf(_step + 1, _totalSteps),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              _StepIndicator(step: _step, total: _totalSteps),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: SingleChildScrollView(
                    key: ValueKey(_step),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: switch (_step) {
                      0 => _buildMainStep(strings),
                      1 => _buildModeStep(strings),
                      _ => _buildModeSetupStep(strings),
                    },
                  ),
                ),
              ),
              _buildBottomBar(strings),
            ],
          ),
        ),
      ),
    );
  }

  String _titleForStep(AppStrings strings) => switch (_step) {
    0 => strings.newChat,
    1 => strings.chooseMode,
    _ => modeLabel(strings, _mode),
  };

  Widget _buildMainStep(AppStrings strings) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: _pickAvatar,
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(20),
                  image: _avatarPath != null
                      ? DecorationImage(
                          image: FileImage(File(_avatarPath!)),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _avatarPath == null
                    ? Icon(
                        Icons.add_a_photo_outlined,
                        color: scheme.onPrimaryContainer,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: CheckboxListTile(
                value: _avatarPath != null,
                onChanged: (value) {
                  if (value == true) {
                    _pickAvatar();
                  } else {
                    _setAvatar(null, owned: false);
                  }
                },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(strings.addAvatar),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _nameController,
          maxLength: 60,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: '${strings.fieldName} *',
            hintText: strings.fieldNameHint,
            errorText: _nameError,
            counterText: '',
          ),
          onChanged: (_) {
            if (_nameError != null) setState(() => _nameError = null);
          },
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _descriptionController,
          maxLength: 200,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: strings.fieldDescription,
            hintText: strings.fieldDescriptionHint,
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          strings.avatarHint,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
        ),
      ],
    );
  }

  Widget _buildModeStep(AppStrings strings) {
    const modes = ChatMode.values;
    return Column(
      children: [
        Text(
          strings.chooseModeHint,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        for (final mode in modes) ...[
          _ModeCard(
            mode: mode,
            strings: strings,
            selected: _mode == mode,
            enabled: mode != ChatMode.plugin,
            onTap: () => setState(() => _mode = mode),
          ),
          const SizedBox(height: 10),
        ],
        if (_mode == ChatMode.triage || _mode == ChatMode.repetition)
          _HintCard(
            icon: Icons.info_outline,
            text: _mode == ChatMode.triage
                ? strings.setupTriageHint
                : strings.setupRepetitionHint,
          ),
      ],
    );
  }

  Widget _buildModeSetupStep(AppStrings strings) {
    if (_mode == ChatMode.repetition) {
      return _buildRepetitionSetup(strings);
    }
    if (_mode != ChatMode.schedule) {
      final hint = switch (_mode) {
        ChatMode.repetition => strings.setupRepetitionHint,
        ChatMode.triage => strings.setupTriageHint,
        _ => strings.setupPluginHint,
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HintCard(icon: modeIcon(_mode), text: hint),
          const SizedBox(height: 16),
          Text(
            strings.modeSettingsSoon,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.setupScheduleTitle,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          strings.setupScheduleHint,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _actionController,
          maxLength: 120,
          decoration: InputDecoration(
            labelText: strings.reminderAction,
            hintText: strings.reminderActionHint,
            counterText: '',
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _timeController,
          keyboardType: TextInputType.datetime,
          decoration: InputDecoration(
            labelText: strings.reminderTime,
            hintText: strings.reminderTimeHint,
            errorText: _timeError,
            prefixIcon: const Icon(Icons.schedule),
          ),
          onChanged: (_) {
            if (_timeError != null) setState(() => _timeError = null);
          },
        ),
        const SizedBox(height: 18),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(strings.repeatByWeekdays)),
            ButtonSegment(value: true, label: Text(strings.repeatOneOff)),
          ],
          selected: {_oneOff},
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12.5)),
          ),
          onSelectionChanged: (selection) {
            setState(() {
              _oneOff = selection.first;
              _dayError = null;
              _dateError = null;
              _date ??= DateTime.now();
            });
          },
        ),
        const SizedBox(height: 14),
        if (_oneOff) ...[
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(
              _dateError ??
                  (_date == null
                      ? strings.pickDate
                      : '${strings.reminderDate}: ${strings.formatDate(_date!)}'),
            ),
          ),
        ] else ...[
          Text(
            strings.weekdays,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var day = 1; day <= 7; day++)
                FilterChip(
                  label: Text(strings.weekdayShort(day)),
                  selected: _weekdays.contains(day),
                  onSelected: (selected) {
                    setState(() {
                      _dayError = null;
                      if (selected) {
                        _weekdays.add(day);
                      } else {
                        _weekdays.remove(day);
                      }
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            children: [
              TextButton(
                onPressed: () => setState(() {
                  _weekdays
                    ..clear()
                    ..addAll([1, 2, 3, 4, 5]);
                }),
                child: Text(strings.weekdaysShort),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _weekdays
                    ..clear()
                    ..addAll([6, 7]);
                }),
                child: Text(strings.weekends),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _weekdays
                    ..clear()
                    ..addAll([1, 2, 3, 4, 5, 6, 7]);
                }),
                child: Text(strings.everyDay),
              ),
            ],
          ),
          if (_dayError != null) ...[
            const SizedBox(height: 4),
            Text(
              _dayError!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildRepetitionSetup(AppStrings strings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.setupRepetitionTitle,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          strings.setupRepetitionHint,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _materialsController,
          minLines: 4,
          maxLines: 8,
          decoration: InputDecoration(
            labelText: strings.setupRepetitionMaterials,
            hintText: strings.setupRepetitionMaterialsHint,
            errorText: _materialsError,
            alignLabelWithHint: true,
          ),
          onChanged: (_) {
            if (_materialsError != null) {
              setState(() => _materialsError = null);
            }
          },
        ),
        const SizedBox(height: 16),
        Text(
          strings.setupRepetitionScheduling,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SegmentedButton<RepetitionScheduling>(
          segments: [
            ButtonSegment(
              value: RepetitionScheduling.srs,
              label: Text(strings.setupRepetitionSrs),
            ),
            ButtonSegment(
              value: RepetitionScheduling.manual,
              label: Text(strings.setupRepetitionManual),
            ),
          ],
          selected: {_repetitionScheduling},
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12.5)),
          ),
          onSelectionChanged: (selection) {
            setState(() {
              _repetitionScheduling = selection.first;
              _manualDaysError = null;
            });
          },
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _manualDaysController,
          enabled: _repetitionScheduling == RepetitionScheduling.manual,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: strings.repetitionManualDays,
            errorText: _manualDaysError,
          ),
          onChanged: (_) {
            if (_manualDaysError != null) {
              setState(() => _manualDaysError = null);
            }
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _dailyLimitController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: strings.repetitionDailyLimit,
            errorText: _limitError,
          ),
          onChanged: (_) {
            if (_limitError != null) setState(() => _limitError = null);
          },
        ),
      ],
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: today,
      lastDate: DateTime(today.year + 5, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day);
      _dateError = null;
    });
  }

  Widget _buildBottomBar(AppStrings strings) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant
                .withValues(alpha: 0.4),
          ),
        ),
      ),
      child: Row(
        children: [
          if (_step > 0) ...[
            OutlinedButton(
              onPressed: _saving ? null : () => setState(() => _step--),
              child: Text(strings.back),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: FilledButton(
              onPressed: _saving ? null : _onPrimaryAction,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      _step == _totalSteps - 1 ? strings.create : strings.next,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  void _onPrimaryAction() {
    switch (_step) {
      case 0:
        final name = _nameController.text.trim();
        if (name.isEmpty) {
          setState(() => _nameError = _strings.nameRequired);
          return;
        }
        if (name.length > 60) {
          setState(() => _nameError = _strings.nameTooLong);
          return;
        }
        setState(() => _step = 1);
        return;
      case 1:
        setState(() => _step = 2);
        return;
      default:
        _createChat();
        return;
    }
  }

  Future<void> _createChat() async {
    final strings = _strings;

    if (_mode == ChatMode.schedule) {
      final action = _actionController.text.trim();
      if (action.isNotEmpty) {
        final minutes = ScheduleTime.parseTime(_timeController.text);
        if (minutes == null) {
          setState(() => _timeError = strings.invalidTime);
          return;
        }
        if (_oneOff) {
          if (_date == null) {
            setState(() => _dateError = strings.pickDate);
            return;
          }
        } else if (_weekdays.isEmpty) {
          setState(() => _dayError = strings.noWeekdays);
          return;
        }
      }
    }

    if (_mode == ChatMode.repetition) {
      final materials = _materialsController.text.trim();
      if (materials.isNotEmpty &&
          DataImportService.parsePairs(materials).isEmpty) {
        setState(() => _materialsError = strings.repetitionBadText);
        return;
      }
      final days = int.tryParse(_manualDaysController.text.trim());
      if (days == null || days < 1 || days > 3650) {
        setState(() => _manualDaysError = strings.repetitionInvalidDays);
        return;
      }
      final limit = int.tryParse(_dailyLimitController.text.trim());
      if (limit == null || limit < 1 || limit > 500) {
        setState(() => _limitError = strings.repetitionInvalidLimit);
        return;
      }
    }

    setState(() => _saving = true);
    try {
      final chatRepo = ref.read(chatRepositoryProvider);
      final chatId = await chatRepo.createChat(
        title: _nameController.text.trim(),
        description: _clean(_descriptionController.text),
        avatarPath: _avatarPath,
        mode: _mode,
      );
      _created = true;

      await chatRepo.addMessage(
        chatId: chatId,
        text: _welcomeText(strings),
        role: MessageRole.bot,
      );

      if (_mode == ChatMode.repetition) {
        final repRepo = ref.read(repetitionRepositoryProvider);
        final dataRepo = ref.read(dataRepositoryProvider);
        final containerId = await repRepo.createContainer(
          title: _nameController.text.trim(),
          description: _clean(_descriptionController.text),
          content: _materialsController.text,
          scheduling: _repetitionScheduling,
          manualIntervalDays:
              int.tryParse(_manualDaysController.text.trim()) ?? 1,
          dailyLimit: int.tryParse(_dailyLimitController.text.trim()) ?? 20,
        );
        final container = await dataRepo.getById(containerId);
        if (container != null) {
          await dataRepo.attachToChat(chatId: chatId, item: container);
        }
      }

      if (_mode == ChatMode.schedule) {
        final action = _actionController.text.trim();
        if (action.isNotEmpty) {
          final minutes = ScheduleTime.parseTime(_timeController.text)!;
          await ref.read(reminderSchedulerProvider).requestPermissions();
          await ref
              .read(scheduleRepositoryProvider)
              .add(
                chatId: chatId,
                action: action,
                timeMinutes: minutes,
                weekdaysMask: _oneOff ? 0 : ScheduleTime.weekdayMask(_weekdays),
                oneOffDate: _oneOff ? _date : null,
                notificationTitle: strings.notificationTitle(action),
                notificationBody: strings.notificationBody,
                notificationActions: strings.notificationActions,
              );
        }
      }

      if (!mounted) return;
      context.go('/chats/$chatId');
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.createError)));
    }
  }

  String _welcomeText(AppStrings strings) => switch (_mode) {
    ChatMode.schedule => strings.chatWelcomeSchedule,
    ChatMode.repetition => strings.chatWelcomeRepetition,
    ChatMode.triage => strings.chatWelcomeTriage,
    ChatMode.plugin => strings.chatWelcomePlugin,
  };

  Future<void> _pickAvatar() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        imageQuality: 85,
      );
      if (image == null) return;

      // image_picker отдаёт файл из кэша: копируем его в постоянную папку
      // приложения, чтобы аватар не пропал после очистки кэша.
      String target = image.path;
      var owned = false;
      try {
        final docs = await getApplicationDocumentsDirectory();
        final avatars = Directory(p.join(docs.path, 'avatars'));
        await avatars.create(recursive: true);
        final ext = p.extension(image.path);
        target = p.join(
          avatars.path,
          '${const Uuid().v4()}${ext.isEmpty ? '.jpg' : ext}',
        );
        await File(image.path).copy(target);
        owned = true;
      } catch (_) {
        // Не удалось скопировать — используем исходный путь.
      }

      if (!mounted) {
        if (owned) {
          unawaited(File(target).delete().then((_) {}, onError: (_) {}));
        }
        return;
      }
      _setAvatar(target, owned: owned);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(_strings.selectAvatarGallery)));
    }
  }

  void _setAvatar(String? path, {required bool owned}) {
    final oldPath = _avatarPath;
    final oldOwned = _avatarOwned;
    setState(() {
      _avatarPath = path;
      _avatarOwned = owned;
    });
    if (oldOwned && oldPath != null && oldPath != path) {
      unawaited(File(oldPath).delete().then((_) {}, onError: (_) {}));
    }
  }

  Future<void> _handleBack() async {
    if (_saving) return;
    if (_step > 0) {
      setState(() => _step--);
      return;
    }
    if (!_isDirty) {
      if (mounted) context.pop();
      return;
    }
    final strings = _strings;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.exitTitle),
        content: Text(strings.exitBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.stay),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.leave),
          ),
        ],
      ),
    );
    if (leave == true && mounted) context.pop();
  }

  static String? _clean(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.mode,
    required this.strings,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final ChatMode mode;
  final AppStrings strings;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final borderColor = selected
        ? scheme.primary
        : scheme.outlineVariant.withValues(alpha: 0.6);

    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: selected
            ? scheme.primaryContainer.withValues(alpha: 0.35)
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: enabled ? onTap : null,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor, width: selected ? 2 : 1),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(modeIcon(mode), color: scheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        modeLabel(strings, mode),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _description(strings),
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                      if (!enabled) ...[
                        const SizedBox(height: 6),
                        Text(
                          strings.pluginUnavailable,
                          style: TextStyle(color: scheme.error, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: selected ? scheme.primary : scheme.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _description(AppStrings strings) => switch (mode) {
    ChatMode.schedule => strings.modeScheduleDesc,
    ChatMode.repetition => strings.modeRepetitionDesc,
    ChatMode.triage => strings.modeTriageDesc,
    ChatMode.plugin => strings.modePluginDesc,
  };
}

class _HintCard extends StatelessWidget {
  const _HintCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                height: 1.4,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 4,
                decoration: BoxDecoration(
                  color: i <= step
                      ? scheme.primary
                      : scheme.outlineVariant.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (i != total - 1) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}
