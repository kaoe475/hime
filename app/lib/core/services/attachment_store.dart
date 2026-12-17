import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Хранилище вложений: по умолчанию внутри приложения в
/// `Documents/attachments/<категория>/`. Файлы копируются к себе, чтобы
/// не зависеть от кэша файлового пикера.
class AttachmentStore {
  AttachmentStore({Future<Directory> Function()? baseDirectory, Uuid? uuid})
    : _baseDirectory = baseDirectory ?? _defaultBaseDirectory,
      _uuid = uuid ?? const Uuid();

  final Future<Directory> Function() _baseDirectory;
  final Uuid _uuid;

  static Future<Directory> _defaultBaseDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'attachments'));
  }

  Future<Directory> baseDirectory() => _baseDirectory();

  static const _imageExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.bmp',
    '.heic',
    '.svg',
  };

  static const _audioExtensions = {
    '.mp3',
    '.m4a',
    '.aac',
    '.ogg',
    '.opus',
    '.wav',
    '.flac',
  };

  static String categoryFor(String fileName) {
    final ext = p.extension(fileName).toLowerCase();
    if (_imageExtensions.contains(ext)) return 'images';
    if (_audioExtensions.contains(ext)) return 'audio';
    return 'documents';
  }

  static String safeName(String fileName) {
    final base = p
        .basename(fileName)
        .replaceAll(RegExp(r'[^\w.\-]+', unicode: true), '_');
    final trimmed = base.length > 80 ? base.substring(base.length - 80) : base;
    return trimmed.isEmpty || trimmed == '.' || trimmed == '..'
        ? 'file'
        : trimmed;
  }

  Future<String> importStream(
    Stream<List<int>> data, {
    required String fileName,
  }) async {
    final dir = await _baseDirectory();
    final targetDir = Directory(p.join(dir.path, categoryFor(fileName)));
    await targetDir.create(recursive: true);
    final target = p.join(
      targetDir.path,
      '${_uuid.v4()}_${safeName(fileName)}',
    );
    final sink = File(target).openWrite();
    try {
      await sink.addStream(data);
    } finally {
      await sink.close();
    }
    return target;
  }

  Future<String> importBytes(List<int> bytes, {required String fileName}) =>
      importStream(Stream.value(bytes), fileName: fileName);

  Future<String> importFile(String sourcePath, {String? fileName}) {
    final file = File(sourcePath);
    return importStream(
      file.openRead(),
      fileName: fileName ?? p.basename(sourcePath),
    );
  }

  /// Удаляет файл, только если он лежит внутри папки вложений.
  Future<void> delete(String? path) async {
    if (path == null || path.isEmpty) return;
    final dir = await _baseDirectory();
    final base = p.normalize(p.absolute(dir.path));
    final target = p.normalize(p.absolute(path));
    if (!p.isWithin(base, target)) return;
    try {
      final file = File(target);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Файл уже удалён или недоступен — не критично.
    }
  }

  Future<int?> fileSize(String? path) async {
    if (path == null || path.isEmpty) return null;
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      return await file.length();
    } catch (_) {
      return null;
    }
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes Б';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} КБ';
    final mb = kb / 1024;
    if (mb < 1024) return '${mb.toStringAsFixed(1)} МБ';
    return '${(mb / 1024).toStringAsFixed(1)} ГБ';
  }
}
