import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../data/mappers.dart';
import '../data/settings_repository.dart';
import '../database/app_database.dart';
import '../i18n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/data_item.dart';
import '../notifications/reminder_scheduler.dart';
import 'attachment_store.dart';

/// Экспорт и восстановление всего архива: JSON-дамп БД + вложения в zip.
class BackupService {
  BackupService({
    required this._db,
    required this._scheduler,
    required this._attachments,
    required this._strings,
    required SettingsRepository settingsRepository,
  }) : _settings = settingsRepository;

  final AppDatabase _db;
  final ReminderScheduler _scheduler;
  final SettingsRepository _settings;
  final AttachmentStore _attachments;
  final AppStrings _strings;

  static const format = 'hime-backup';
  static const version = 3;
  static const _manifestName = 'backup.json';

  Future<Uint8List> exportArchive({DateTime? now}) async {
    final chats = await _db.select(_db.chats).get();
    final messages = await _db.select(_db.messages).get();
    final events = await _db.select(_db.scheduleEvents).get();
    final dataItems = await _db.select(_db.dataItems).get();
    final tags = await _db.select(_db.tags).get();
    final dataItemTags = await _db.select(_db.dataItemTags).get();
    final chatDataLinks = await _db.select(_db.chatDataLinks).get();
    final repetitionContainers = await _db
        .select(_db.repetitionContainers)
        .get();
    final repeatItems = await _db.select(_db.repeatItems).get();
    final reviewLogs = await _db.select(_db.reviewLogs).get();
    final settings = await _settings.load();

    final archive = Archive();

    for (final item in dataItems) {
      if (item.type != DataType.file.id || item.filePath == null) continue;
      final file = File(item.filePath!);
      if (!await file.exists()) continue;
      final entryName =
          'files/${item.id}/${AttachmentStore.safeName(p.basename(file.path))}';
      final bytes = await file.readAsBytes();
      archive.addFile(ArchiveFile(entryName, bytes.length, bytes));
    }

    final payload = <String, dynamic>{
      'format': format,
      'version': version,
      'exportedAt': (now ?? DateTime.now()).toIso8601String(),
      'chats': chats.map((row) => row.toJson()).toList(),
      'messages': messages.map((row) => row.toJson()).toList(),
      'scheduleEvents': events.map((row) => row.toJson()).toList(),
      'dataItems': dataItems.map((row) => row.toJson()).toList(),
      'tags': tags.map((row) => row.toJson()).toList(),
      'dataItemTags': dataItemTags.map((row) => row.toJson()).toList(),
      'chatDataLinks': chatDataLinks.map((row) => row.toJson()).toList(),
      'repetitionContainers': repetitionContainers
          .map((row) => row.toJson())
          .toList(),
      'repeatItems': repeatItems.map((row) => row.toJson()).toList(),
      'reviewLogs': reviewLogs.map((row) => row.toJson()).toList(),
      'settings': <String, dynamic>{
        'theme': settings.theme.id,
        'languageCode': settings.languageCode,
        'dataView': settings.dataView.id,
      },
    };
    final manifest = utf8.encode(jsonEncode(payload));
    archive.addFile(ArchiveFile(_manifestName, manifest.length, manifest));

    final encoded = ZipEncoder().encode(archive);
    if (encoded == null) {
      throw StateError('Не удалось собрать архив');
    }
    return Uint8List.fromList(encoded);
  }

  /// Полностью заменяет данные на содержимое архива.
  /// Бросает [FormatException], если файл не является архивом HiMe.
  Future<void> restoreArchive(Uint8List bytes) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const FormatException('Файл не является zip-архивом');
    }

    ArchiveFile? manifestFile;
    for (final file in archive.files) {
      if (file.name == _manifestName && file.isFile) {
        manifestFile = file;
        break;
      }
    }
    if (manifestFile == null) {
      throw const FormatException('В архиве нет backup.json');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(manifestFile.content as List<int>));
    } catch (_) {
      throw const FormatException('Повреждён backup.json');
    }
    if (decoded is! Map<String, dynamic> || decoded['format'] != format) {
      throw const FormatException('Неизвестный формат архива');
    }
    final archiveVersion = decoded['version'];
    // Версии 1–2 не содержали части таблиц — восстанавливаем их пустыми.
    if (archiveVersion is! int ||
        archiveVersion < 1 ||
        archiveVersion > version) {
      throw FormatException('Неподдерживаемая версия архива: $archiveVersion');
    }

    final chats = _parseList(decoded['chats'], ChatRow.fromJson, 'chats');
    final messages = _parseList(
      decoded['messages'],
      MessageRow.fromJson,
      'messages',
    );
    final events = _parseList(
      decoded['scheduleEvents'],
      ScheduleEventRow.fromJson,
      'scheduleEvents',
    );
    var dataItems = _parseList(
      decoded['dataItems'],
      DataItemRow.fromJson,
      'dataItems',
    );
    final tags = _parseOptionalList(decoded['tags'], TagRow.fromJson, 'tags');
    final dataItemTags = _parseOptionalList(
      decoded['dataItemTags'],
      DataItemTagRow.fromJson,
      'dataItemTags',
    );
    final chatDataLinks = _parseOptionalList(
      decoded['chatDataLinks'],
      ChatDataLinkRow.fromJson,
      'chatDataLinks',
    );
    final repetitionContainers = _parseOptionalList(
      decoded['repetitionContainers'],
      RepetitionContainerRow.fromJson,
      'repetitionContainers',
    );
    final repeatItems = _parseOptionalList(
      decoded['repeatItems'],
      RepeatItemRow.fromJson,
      'repeatItems',
    );
    final reviewLogs = _parseOptionalList(
      decoded['reviewLogs'],
      ReviewLogRow.fromJson,
      'reviewLogs',
    );

    // Достаём вложения из zip и подставляем новые пути.
    final zipFiles = <String, ArchiveFile>{
      for (final file in archive.files)
        if (file.isFile && file.name.startsWith('files/')) file.name: file,
    };
    final restored = <DataItemRow>[];
    for (final item in dataItems) {
      if (item.type != DataType.file.id) {
        restored.add(item);
        continue;
      }
      final prefix = 'files/${item.id}/';
      ArchiveFile? entry;
      for (final candidate in zipFiles.entries) {
        if (candidate.key.startsWith(prefix)) {
          entry = candidate.value;
          break;
        }
      }
      if (entry == null) {
        restored.add(item.copyWith(filePath: const Value<String?>(null)));
        continue;
      }
      final found = entry;
      try {
        final fileName = found.name.substring(prefix.length);
        final path = await _attachments.importBytes(
          found.content as List<int>,
          fileName: fileName,
        );
        restored.add(item.copyWith(filePath: Value(path)));
      } catch (_) {
        restored.add(item.copyWith(filePath: const Value<String?>(null)));
      }
    }
    dataItems = restored;

    // Снимаем старые будильники и запоминаем старые вложения для чистки.
    final oldEvents = await _db.select(_db.scheduleEvents).get();
    for (final row in oldEvents) {
      try {
        await _scheduler.cancel(row.toDomain());
      } catch (_) {
        // Будильник мог быть уже неактуален.
      }
    }
    final oldFiles = (await _db.select(_db.dataItems).get())
        .map((row) => row.filePath)
        .whereType<String>()
        .toList();

    await _db.transaction(() async {
      await _db.delete(_db.chatDataLinks).go();
      await _db.delete(_db.dataItemTags).go();
      await _db.delete(_db.tags).go();
      await _db.delete(_db.messages).go();
      await _db.delete(_db.scheduleEvents).go();
      await _db.delete(_db.chats).go();
      await _db.delete(_db.reviewLogs).go();
      await _db.delete(_db.repeatItems).go();
      await _db.delete(_db.repetitionContainers).go();
      await _db.delete(_db.dataItems).go();

      for (final row in chats) {
        await _db.into(_db.chats).insert(row);
      }
      for (final row in messages) {
        await _db.into(_db.messages).insert(row);
      }
      for (final row in events) {
        await _db.into(_db.scheduleEvents).insert(row);
      }
      for (final row in dataItems) {
        await _db.into(_db.dataItems).insert(row);
      }
      for (final row in tags) {
        await _db.into(_db.tags).insert(row);
      }
      for (final row in dataItemTags) {
        await _db.into(_db.dataItemTags).insert(row);
      }
      for (final row in chatDataLinks) {
        await _db.into(_db.chatDataLinks).insert(row);
      }
      for (final row in repetitionContainers) {
        await _db.into(_db.repetitionContainers).insert(row);
      }
      for (final row in repeatItems) {
        await _db.into(_db.repeatItems).insert(row);
      }
      for (final row in reviewLogs) {
        await _db.into(_db.reviewLogs).insert(row);
      }
    });

    for (final path in oldFiles) {
      await _attachments.delete(path);
    }

    for (final row in events) {
      if (!row.enabled) continue;
      final event = row.toDomain();
      try {
        await _scheduler.schedule(
          event,
          title: _strings.notificationTitle(event.action),
          body: _strings.notificationBody,
          actions: _strings.notificationActions,
        );
      } catch (_) {
        // Восстановление данных не должно падать из-за будильника.
      }
    }

    final settingsJson = decoded['settings'];
    if (settingsJson is Map<String, dynamic>) {
      await _settings.save(
        AppSettings(
          theme: ThemePreference.fromId(settingsJson['theme'] as String?),
          languageCode: settingsJson['languageCode'] == 'en' ? 'en' : 'ru',
          dataView: DataViewMode.fromId(settingsJson['dataView'] as String?),
        ),
      );
    }
  }

  static List<T> _parseOptionalList<T>(
    Object? raw,
    T Function(Map<String, dynamic> json) fromJson,
    String name,
  ) {
    if (raw == null) return [];
    return _parseList(raw, fromJson, name);
  }

  static List<T> _parseList<T>(
    Object? raw,
    T Function(Map<String, dynamic> json) fromJson,
    String name,
  ) {
    if (raw is! List) {
      throw FormatException('В архиве нет списка $name');
    }
    try {
      return raw.map((entry) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException('Некорректная запись');
        }
        return fromJson(entry);
      }).toList();
    } catch (_) {
      throw FormatException('Повреждённый список $name');
    }
  }
}
