import 'package:material_ui/material_ui.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../../core/models/schedule_time.dart';

class ReminderDraft {
  const ReminderDraft({
    required this.action,
    required this.timeMinutes,
    required this.weekdays,
    this.date,
  });

  final String action;
  final int timeMinutes;

  /// Дни недели для повторяющегося события. Пусто для разового.
  final Set<int> weekdays;

  /// Дата разового события; null — повтор по дням недели.
  final DateTime? date;

  bool get isOneOff => date != null;
}

Future<ReminderDraft?> showReminderDialog(
  BuildContext context,
  AppStrings strings, {
  ReminderDraft? initial,
}) {
  return showDialog<ReminderDraft>(
    context: context,
    builder: (context) => _ReminderDialog(strings: strings, initial: initial),
  );
}

class _ReminderDialog extends StatefulWidget {
  const _ReminderDialog({required this.strings, this.initial});

  final AppStrings strings;
  final ReminderDraft? initial;

  @override
  State<_ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<_ReminderDialog> {
  late final TextEditingController _actionController;
  late final TextEditingController _timeController;
  late final Set<int> _weekdays;
  late bool _oneOff;
  DateTime? _date;
  String? _actionError;
  String? _timeError;
  String? _dayError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _actionController = TextEditingController(text: initial?.action ?? '');
    _timeController = TextEditingController(
      text: initial == null
          ? '20:00'
          : ScheduleTime.formatTime(initial.timeMinutes),
    );
    _weekdays = {...?initial?.weekdays};
    if (_weekdays.isEmpty) _weekdays.add(DateTime.now().weekday);
    _date = initial?.date;
    _oneOff = initial?.date != null;
  }

  @override
  void dispose() {
    _actionController.dispose();
    _timeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    return AlertDialog(
      title: Text(strings.addReminder),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _actionController,
              autofocus: true,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: strings.reminderAction,
                hintText: strings.reminderActionHint,
                errorText: _actionError,
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _timeController,
              keyboardType: TextInputType.datetime,
              decoration: InputDecoration(
                labelText: strings.reminderTime,
                hintText: strings.reminderTimeHint,
                errorText: _timeError,
                prefixIcon: const Icon(Icons.schedule),
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(strings.repeatByWeekdays),
                ),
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
                  _date ??= DateTime.now();
                });
              },
            ),
            const SizedBox(height: 12),
            if (_oneOff)
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(
                  _date == null
                      ? strings.pickDate
                      : '${strings.reminderDate}: ${strings.formatDate(_date!)}',
                ),
              )
            else ...[
              Text(
                strings.weekdays,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (var day = 1; day <= 7; day++)
                    FilterChip(
                      label: Text(
                        strings.weekdayShort(day),
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: _weekdays.contains(day),
                      visualDensity: VisualDensity.compact,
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
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(strings.save)),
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
      _dayError = null;
    });
  }

  void _submit() {
    final strings = widget.strings;
    final action = _actionController.text.trim();
    final minutes = ScheduleTime.parseTime(_timeController.text);

    setState(() {
      _actionError = action.isEmpty ? strings.reminderAction : null;
      _timeError = minutes == null ? strings.invalidTime : null;
      _dayError = !_oneOff && _weekdays.isEmpty ? strings.noWeekdays : null;
    });

    if (action.isEmpty || minutes == null) return;
    if (!_oneOff && _weekdays.isEmpty) return;

    Navigator.of(context).pop(
      ReminderDraft(
        action: action,
        timeMinutes: minutes,
        weekdays: _oneOff ? <int>{} : _weekdays,
        date: _oneOff ? (_date ?? DateTime.now()) : null,
      ),
    );
  }
}
