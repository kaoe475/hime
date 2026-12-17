import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/models/chat.dart';
import '../../../core/models/chat_mode.dart';

IconData modeIcon(ChatMode mode) => switch (mode) {
  ChatMode.schedule => Icons.event_repeat,
  ChatMode.repetition => Icons.style_outlined,
  ChatMode.triage => Icons.auto_awesome_outlined,
  ChatMode.plugin => Icons.extension_outlined,
};

String modeLabel(AppStrings strings, ChatMode mode) => switch (mode) {
  ChatMode.schedule => strings.modeSchedule,
  ChatMode.repetition => strings.modeRepetition,
  ChatMode.triage => strings.modeTriage,
  ChatMode.plugin => strings.modePlugin,
};

String formatChatTime(DateTime? time, AppStrings strings) {
  if (time == null) return '';
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final date = DateTime(time.year, time.month, time.day);
  final diff = today.difference(date).inDays;
  if (diff == 0) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }
  if (diff == 1) return strings.yesterday;
  if (date.year == now.year) {
    return '${time.day.toString().padLeft(2, '0')}.'
        '${time.month.toString().padLeft(2, '0')}';
  }
  return '${time.day.toString().padLeft(2, '0')}.'
      '${time.month.toString().padLeft(2, '0')}.'
      '${time.year % 100}';
}

/// Короткая строка-превью для списка чатов.
String chatPreview(ChatSummary summary, AppStrings strings) {
  final last = summary.lastMessage;
  if (last != null && last.trim().isNotEmpty) return last.trim();
  return switch (summary.chat.mode) {
    ChatMode.schedule => strings.modeScheduleDesc,
    ChatMode.repetition => strings.modeRepetitionDesc,
    ChatMode.triage => strings.modeTriageDesc,
    ChatMode.plugin => strings.modePluginDesc,
  };
}

String chatInitial(String title) {
  final trimmed = title.trim();
  if (trimmed.isEmpty) return '?';
  return String.fromCharCode(trimmed.runes.first).toUpperCase();
}
