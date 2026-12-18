import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../models/data_item.dart';

/// Результат разбора файла или вставленного текста перед сохранением в «Данные».
class ImportResult {
  const ImportResult({
    required this.type,
    required this.title,
    required this.content,
    required this.entries,
    this.skipped = 0,
    this.pairs = const [],
  });

  final DataType type;
  final String title;
  final String content;
  final int entries;
  final int skipped;

  /// Пары «вопрос — ответ» для типов dictionary/card (если применимо).
  final List<(String, String)> pairs;
}

/// Чистый разбор импортируемых данных без обращения к БД и Flutter.
///
/// Поддерживает CSV/TSV, обычный текст и Markdown-заметки.
class DataImportService {
  static const supportedExtensions = ['csv', 'tsv', 'txt', 'md', 'markdown'];

  static const pasteTypes = [
    DataType.note,
    DataType.list,
    DataType.dictionary,
    DataType.card,
  ];

  static ImportResult parseFile({
    required String fileName,
    required String rawText,
  }) {
    final text = _stripBom(rawText);
    final ext = p.extension(fileName).toLowerCase();
    final title = _titleFromFileName(fileName);

    if (ext == '.csv' || ext == '.tsv') {
      return _parseTableFile(
        text,
        delimiter: ext == '.tsv' ? '\t' : null,
        title: title,
      );
    }
    if (ext == '.md' || ext == '.markdown') {
      return _parseMarkdown(text, title);
    }
    if (ext == '.txt') {
      final content = text.trim();
      if (content.isEmpty) {
        throw const FormatException('Файл пуст');
      }
      return ImportResult(
        type: DataType.note,
        title: title,
        content: content,
        entries: 1,
      );
    }
    throw const FormatException('Неподдерживаемый формат файла');
  }

  /// Разбирает коллекцию Anki (`.apkg`): достаёт заметки из SQLite-базы
  /// внутри zip и превращает их в карточки «вопрос — ответ».
  static ImportResult parseApkg({
    required String fileName,
    required List<int> bytes,
  }) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const FormatException('Повреждённый APKG');
    }

    ArchiveFile? collection;
    var hasUnsupportedBinary = false;
    for (final entry in archive.files) {
      if (!entry.isFile) continue;
      if (entry.name == 'collection.anki21' && collection == null) {
        collection = entry;
      } else if (entry.name == 'collection.anki2' && collection == null) {
        collection = entry;
      } else if (entry.name == 'collection.anki21b') {
        hasUnsupportedBinary = true;
      }
    }
    if (collection != null && collection.name == 'collection.anki2') {
      // Если рядом есть anki21, предпочитаем его.
      for (final entry in archive.files) {
        if (entry.isFile && entry.name == 'collection.anki21') {
          collection = entry;
          break;
        }
      }
    }
    if (collection == null) {
      throw FormatException(
        hasUnsupportedBinary
            ? 'Новый формат APKG (collection.anki21b) пока не поддерживается'
            : 'В архиве нет базы Anki',
      );
    }

    final tempDir = Directory.systemTemp.createTempSync('hime_apkg_');
    try {
      final dbFile = File(p.join(tempDir.path, 'collection.sqlite'));
      dbFile.writeAsBytesSync(collection.content as List<int>);
      final db = sqlite3.open(dbFile.path);
      try {
        return _readAnkiDatabase(db, fileName);
      } finally {
        db.close();
      }
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Не удалось прочитать базу Anki');
    } finally {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {
        // Временную папку уберёт система.
      }
    }
  }

  static ImportResult _readAnkiDatabase(Database db, String fileName) {
    final pairs = <(String, String)>[];
    var skipped = 0;
    final result = db.select('SELECT flds FROM notes ORDER BY id');
    for (final row in result) {
      final flds = (row['flds'] as String? ?? '').split('\x1f');
      if (flds.isEmpty) {
        skipped++;
        continue;
      }
      final front = _cleanAnkiField(flds.first);
      if (front.isEmpty) {
        skipped++;
        continue;
      }
      var back = '';
      for (var i = 1; i < flds.length; i++) {
        back = _cleanAnkiField(flds[i]);
        if (back.isNotEmpty) break;
      }
      if (back.isEmpty) {
        skipped++;
        continue;
      }
      pairs.add((front, back));
    }
    if (pairs.isEmpty) {
      throw const FormatException('В коллекции Anki нет карточек с ответами');
    }
    final title = _ankiDeckTitle(db) ?? _titleFromFileName(fileName);
    return ImportResult(
      type: DataType.card,
      title: title,
      content: pairs.map((pair) => '${pair.$1} — ${pair.$2}').join('\n'),
      entries: pairs.length,
      skipped: skipped,
      pairs: pairs,
    );
  }

  static String? _ankiDeckTitle(Database db) {
    try {
      final colRows = db.select('SELECT decks FROM col WHERE id = 1');
      if (colRows.isEmpty) return null;
      final rawDecks = colRows.first['decks'] as String?;
      if (rawDecks == null || rawDecks.isEmpty) return null;
      final decks = jsonDecode(rawDecks);
      if (decks is! Map<String, dynamic>) return null;
      final counts = <String, int>{};
      for (final row in db.select(
        'SELECT did, COUNT(*) AS cnt FROM cards GROUP BY did',
      )) {
        counts['${row['did']}'] = (row['cnt'] as num).toInt();
      }
      var bestName = '';
      var bestCount = 0;
      for (final entry in counts.entries) {
        final deck = decks[entry.key];
        if (deck is! Map<String, dynamic>) continue;
        final name = (deck['name'] as String? ?? '').trim();
        if (name.isEmpty || name == 'Default') continue;
        if (entry.value > bestCount) {
          bestCount = entry.value;
          bestName = name;
        }
      }
      if (bestName.isEmpty) return null;
      final title = bestName.replaceAll('::', ' / ');
      return title.length > 120 ? title.substring(0, 120).trim() : title;
    } catch (_) {
      return null;
    }
  }

  static String _cleanAnkiField(String raw) {
    var text = raw
        .replaceAll(RegExp(r'\[sound:[^\]]*\]'), '')
        .replaceAllMapped(
          RegExp(r'\{\{c\d+::(.*?)(?:::[^}]*)?\}\}'),
          (match) => match.group(1) ?? '',
        )
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'</(?:div|p|li)>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text;
  }

  static ImportResult parseText({
    required DataType type,
    required String title,
    required String rawText,
  }) {
    final text = _stripBom(rawText);
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw const FormatException('Введите название');
    }

    switch (type) {
      case DataType.note:
        final content = text.trim();
        if (content.isEmpty) {
          throw const FormatException('Нет данных для импорта');
        }
        return ImportResult(
          type: DataType.note,
          title: cleanTitle,
          content: content,
          entries: 1,
        );
      case DataType.list:
        final lines = _listLines(text);
        if (lines.isEmpty) {
          throw const FormatException('Нет данных для импорта');
        }
        return ImportResult(
          type: DataType.list,
          title: cleanTitle,
          content: lines.join('\n'),
          entries: lines.length,
        );
      case DataType.dictionary:
      case DataType.card:
        final parsed = _pairLines(text);
        if (parsed.pairs.isEmpty) {
          throw const FormatException('Нет данных для импорта');
        }
        final content = parsed.pairs
            .map((pair) => '${pair.$1} — ${pair.$2}')
            .join('\n');
        return ImportResult(
          type: type,
          title: cleanTitle,
          content: content,
          entries: parsed.pairs.length,
          skipped: parsed.skipped,
          pairs: parsed.pairs,
        );
      default:
        throw ArgumentError.value(type, 'type', 'Неподдерживаемый тип');
    }
  }

  /// Пары «вопрос — ответ» из текста (для контейнеров повторения).
  static List<(String, String)> parsePairs(String text) =>
      _pairLines(text).pairs;

  /// Разбирает CSV/TSV с поддержкой кавычек и экранированных кавычек.
  static List<List<String>> parseDelimited(String input, {String? delimiter}) {
    final text = _stripBom(input);
    final delim = delimiter ?? _detectDelimiter(text);
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    var i = 0;

    void finishField() {
      row.add(field.toString());
      field.clear();
    }

    void finishRow() {
      finishField();
      rows.add(row);
      row = <String>[];
    }

    while (i < text.length) {
      final char = text[i];
      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i += 2;
            continue;
          }
          inQuotes = false;
        } else if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') {
          field.write('\n');
          i += 2;
          continue;
        } else {
          field.write(char);
        }
        i++;
        continue;
      }

      if (char == '"' && field.isEmpty) {
        inQuotes = true;
      } else if (char == delim) {
        finishField();
      } else if (char == '\r' || char == '\n') {
        if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') {
          i++;
        }
        finishRow();
      } else {
        field.write(char);
      }
      i++;
    }

    if (field.isNotEmpty || row.isNotEmpty) {
      finishRow();
    }

    return rows
        .where((cells) => cells.any((cell) => cell.trim().isNotEmpty))
        .toList();
  }

  static ImportResult _parseTableFile(
    String text, {
    required String? delimiter,
    required String title,
  }) {
    final rows = parseDelimited(text, delimiter: delimiter);
    if (rows.isEmpty) {
      throw const FormatException('Нет данных для импорта');
    }
    final maxColumns = rows
        .map((row) => row.length)
        .fold<int>(0, (max, length) => length > max ? length : max);

    if (maxColumns <= 1) {
      final lines = rows
          .map((row) => row.isEmpty ? '' : row.first.trim())
          .where((line) => line.isNotEmpty)
          .toList();
      if (lines.isEmpty) {
        throw const FormatException('Нет данных для импорта');
      }
      return ImportResult(
        type: DataType.list,
        title: title,
        content: lines.join('\n'),
        entries: lines.length,
      );
    }

    if (maxColumns == 2) {
      final pairs = <String>[];
      var skipped = 0;
      for (final row in rows) {
        final first = row.isNotEmpty ? row[0].trim() : '';
        final second = row.length > 1 ? row[1].trim() : '';
        if (first.isEmpty && second.isEmpty) continue;
        if (first.isEmpty || second.isEmpty) {
          skipped++;
          continue;
        }
        pairs.add('$first — $second');
      }
      if (pairs.isEmpty) {
        throw const FormatException('Нет данных для импорта');
      }
      return ImportResult(
        type: DataType.dictionary,
        title: title,
        content: pairs.join('\n'),
        entries: pairs.length,
        skipped: skipped,
      );
    }

    final lines = rows
        .map(
          (row) =>
              row.map((cell) => cell.trim().replaceAll('\n', ' ')).join(' | '),
        )
        .toList();
    return ImportResult(
      type: DataType.table,
      title: title,
      content: lines.join('\n'),
      entries: lines.length,
    );
  }

  static ImportResult _parseMarkdown(String text, String fallbackTitle) {
    final content = text.trim();
    if (content.isEmpty) {
      throw const FormatException('Файл пуст');
    }
    final title = _markdownTitle(content) ?? fallbackTitle;
    return ImportResult(
      type: DataType.note,
      title: title,
      content: content,
      entries: 1,
    );
  }

  static String? _markdownTitle(String content) {
    var lines = content.split('\n');
    var index = 0;
    // Пропускаем YAML frontmatter Obsidian.
    if (lines.isNotEmpty && lines.first.trim() == '---') {
      for (var i = 1; i < lines.length; i++) {
        if (lines[i].trim() == '---') {
          index = i + 1;
          break;
        }
      }
    }
    final heading = RegExp(r'^#\s+(.+?)\s*$');
    for (var i = index; i < lines.length; i++) {
      final match = heading.firstMatch(lines[i]);
      if (match != null) {
        final title = match.group(1)!.trim();
        if (title.isNotEmpty) {
          return title.length > 120 ? title.substring(0, 120).trim() : title;
        }
      }
    }
    return null;
  }

  static List<String> _listLines(String text) {
    final bullet = RegExp(r'^\s*(?:[-*•]|\d+[.)])\s+');
    final result = <String>[];
    for (final raw in text.split('\n')) {
      final line = raw.trim().replaceFirst(bullet, '').trim();
      if (line.isNotEmpty) result.add(line);
    }
    return result;
  }

  static ({List<(String, String)> pairs, int skipped}) _pairLines(String text) {
    final bullet = RegExp(r'^\s*(?:[-*•]|\d+[.)])\s+');
    final separator = RegExp(r'\t|\s+[—–-]\s+|:\s+');
    final pairs = <(String, String)>[];
    var skipped = 0;
    for (final raw in text.split('\n')) {
      final line = raw.trim().replaceFirst(bullet, '').trim();
      if (line.isEmpty) continue;
      final match = separator.firstMatch(line);
      if (match == null) {
        skipped++;
        continue;
      }
      final first = line.substring(0, match.start).trim();
      final second = line.substring(match.end).trim();
      if (first.isEmpty || second.isEmpty) {
        skipped++;
        continue;
      }
      pairs.add((first, second));
    }
    return (pairs: pairs, skipped: skipped);
  }

  static String _detectDelimiter(String text) {
    // Считаем разделители в первой непустой строке, не заглядывая в кавычки.
    var inQuotes = false;
    final counts = <String, int>{'\t': 0, ';': 0, ',': 0};
    for (var i = 0; i < text.length; i++) {
      final char = text[i];
      if (char == '"') {
        inQuotes = !inQuotes;
        continue;
      }
      if (!inQuotes && (char == '\n' || char == '\r')) {
        if (counts.values.any((count) => count > 0)) break;
        continue;
      }
      if (!inQuotes && counts.containsKey(char)) {
        counts[char] = counts[char]! + 1;
      }
    }
    var best = ',';
    var bestCount = 0;
    for (final entry in counts.entries) {
      if (entry.value > bestCount) {
        best = entry.key;
        bestCount = entry.value;
      }
    }
    return best;
  }

  static String _titleFromFileName(String fileName) {
    final base = p.basenameWithoutExtension(fileName).trim();
    if (base.isEmpty) return 'Импорт';
    return base.length > 120 ? base.substring(0, 120).trim() : base;
  }

  static String _stripBom(String text) =>
      text.startsWith('\uFEFF') ? text.substring(1) : text;
}
