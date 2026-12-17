import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hime/core/models/data_item.dart';
import 'package:hime/core/services/data_import_service.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

void main() {
  group('parseDelimited', () {
    test('кавычки, запятые и переводы строк внутри полей', () {
      const csv =
          'word,translation\r\n'
          '"hello, world","привет, мир"\r\n'
          '"say ""hi""","сказать ""привет"""\r\n'
          '"multi\nline","многострочно"\r\n';
      final rows = DataImportService.parseDelimited(csv);
      expect(rows, [
        ['word', 'translation'],
        ['hello, world', 'привет, мир'],
        ['say "hi"', 'сказать "привет"'],
        ['multi\nline', 'многострочно'],
      ]);
    });

    test('определяет разделитель ; и табуляцию', () {
      expect(DataImportService.parseDelimited('a;b\n1;2'), [
        ['a', 'b'],
        ['1', '2'],
      ]);
      expect(DataImportService.parseDelimited('a\tb\tc\n1\t2\t3'), [
        ['a', 'b', 'c'],
        ['1', '2', '3'],
      ]);
    });

    test('пустые строки пропускаются, BOM снимается', () {
      final rows = DataImportService.parseDelimited('\uFEFFa,b\n\n1,2\n');
      expect(rows, [
        ['a', 'b'],
        ['1', '2'],
      ]);
    });
  });

  group('parseFile', () {
    test('CSV из двух колонок становится словарём', () {
      final result = DataImportService.parseFile(
        fileName: 'Английский.csv',
        rawText: 'hello,привет\n\nworld,мир\nbroken\n',
      );
      expect(result.type, DataType.dictionary);
      expect(result.title, 'Английский');
      expect(result.content, 'hello — привет\nworld — мир');
      expect(result.entries, 2);
      expect(result.skipped, 1);
    });

    test('CSV из одной колонки становится списком', () {
      final result = DataImportService.parseFile(
        fileName: 'books.csv',
        rawText: 'Книга 1\nКнига 2\n',
      );
      expect(result.type, DataType.list);
      expect(result.content, 'Книга 1\nКнига 2');
      expect(result.entries, 2);
    });

    test('TSV из трёх колонок становится таблицей', () {
      final result = DataImportService.parseFile(
        fileName: 'budget.tsv',
        rawText: 'месяц\tсумма\tкомментарий\nянварь\t100\tок\n',
      );
      expect(result.type, DataType.table);
      expect(result.content, 'месяц | сумма | комментарий\nянварь | 100 | ок');
      expect(result.entries, 2);
    });

    test('Markdown: заголовок из H1, frontmatter пропускается', () {
      final result = DataImportService.parseFile(
        fileName: 'note.md',
        rawText: '---\ntags: [a]\n---\n# Идеи для HiMe\n\nТекст заметки',
      );
      expect(result.type, DataType.note);
      expect(result.title, 'Идеи для HiMe');
      expect(result.content, contains('Текст заметки'));
    });

    test('Markdown без H1 берёт имя файла', () {
      final result = DataImportService.parseFile(
        fileName: 'мысли.md',
        rawText: 'Просто текст',
      );
      expect(result.title, 'мысли');
    });

    test('TXT сохраняется заметкой', () {
      final result = DataImportService.parseFile(
        fileName: 'план.txt',
        rawText: '  Пункт 1  ',
      );
      expect(result.type, DataType.note);
      expect(result.title, 'план');
      expect(result.content, 'Пункт 1');
    });

    test('пустой файл и неизвестный формат дают FormatException', () {
      expect(
        () => DataImportService.parseFile(fileName: 'a.csv', rawText: ' \n'),
        throwsFormatException,
      );
      expect(
        () => DataImportService.parseFile(fileName: 'a.pdf', rawText: 'data'),
        throwsFormatException,
      );
    });
  });

  group('parseApkg', () {
    test('читает карточки, чистит HTML и берёт имя колоды', () {
      final dir = Directory.systemTemp.createTempSync('hime_apkg_test_');
      try {
        final dbFile = File(p.join(dir.path, 'collection.anki2'));
        final db = sqlite3.open(dbFile.path);
        db.execute('CREATE TABLE notes (id INTEGER PRIMARY KEY, flds TEXT)');
        db.execute(
          'CREATE TABLE cards (id INTEGER PRIMARY KEY, nid INTEGER, did INTEGER)',
        );
        db.execute('CREATE TABLE col (id INTEGER PRIMARY KEY, decks TEXT)');
        db.execute('INSERT INTO col (id, decks) VALUES (1, ?)', [
          jsonEncode({
            '1': {'id': 1, 'name': 'Английский::Слова'},
          }),
        ]);
        db.execute('INSERT INTO notes (id, flds) VALUES (?, ?)', [
          1,
          'hello\x1fпривет',
        ]);
        db.execute('INSERT INTO notes (id, flds) VALUES (?, ?)', [
          2,
          '<b>cat</b>\x1fкот<br>животное',
        ]);
        db.execute('INSERT INTO notes (id, flds) VALUES (?, ?)', [
          3,
          'только вопрос',
        ]);
        db.execute('INSERT INTO cards (id, nid, did) VALUES (1, 1, 1)');
        db.execute('INSERT INTO cards (id, nid, did) VALUES (2, 2, 1)');
        db.execute('INSERT INTO cards (id, nid, did) VALUES (3, 3, 1)');
        db.close();

        final bytes = dbFile.readAsBytesSync();
        final archive = Archive()
          ..addFile(ArchiveFile('collection.anki2', bytes.length, bytes))
          ..addFile(ArchiveFile('media', 2, [123, 125]));
        final encoded = ZipEncoder().encode(archive)!;

        final result = DataImportService.parseApkg(
          fileName: 'English.apkg',
          bytes: encoded,
        );

        expect(result.type, DataType.card);
        expect(result.title, 'Английский / Слова');
        expect(result.content, 'hello — привет\ncat — кот животное');
        expect(result.entries, 2);
        expect(result.skipped, 1);
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('повреждённый архив и архив без базы — FormatException', () {
      expect(
        () => DataImportService.parseApkg(
          fileName: 'broken.apkg',
          bytes: [1, 2, 3],
        ),
        throwsFormatException,
      );
      final archive = Archive()..addFile(ArchiveFile('media', 2, [123, 125]));
      final encoded = ZipEncoder().encode(archive)!;
      expect(
        () =>
            DataImportService.parseApkg(fileName: 'empty.apkg', bytes: encoded),
        throwsFormatException,
      );
    });
  });

  group('parseText', () {
    test('словарь: разные разделители и пропуск строк без пары', () {
      final result = DataImportService.parseText(
        type: DataType.dictionary,
        title: 'Слова',
        rawText: 'hello — привет\nworld\tмир\ncat - кот\ndog: пёс\nпросто строка\n— без левой части',
      );
      expect(result.type, DataType.dictionary);
      expect(
        result.content,
        'hello — привет\nworld — мир\ncat — кот\ndog — пёс',
      );
      expect(result.entries, 4);
      expect(result.skipped, 2);
    });

    test('список чистит маркеры и пустые строки', () {
      final result = DataImportService.parseText(
        type: DataType.list,
        title: 'Дела',
        rawText: '- первое\n\n2. второе\n• третье\n',
      );
      expect(result.content, 'первое\nвторое\nтретье');
      expect(result.entries, 3);
    });

    test('заметка сохраняет текст целиком', () {
      final result = DataImportService.parseText(
        type: DataType.note,
        title: 'Идея',
        rawText: '  Первая строка\nВторая  ',
      );
      expect(result.type, DataType.note);
      expect(result.content, 'Первая строка\nВторая');
    });

    test('пустой текст и пустое название — ошибки', () {
      expect(
        () => DataImportService.parseText(
          type: DataType.list,
          title: 'Список',
          rawText: ' \n ',
        ),
        throwsFormatException,
      );
      expect(
        () => DataImportService.parseText(
          type: DataType.note,
          title: '   ',
          rawText: 'текст',
        ),
        throwsFormatException,
      );
    });
  });
}
