import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../models/data_item.dart';
import '../models/repetition.dart';
import '../services/data_import_service.dart';
import 'data_repository.dart';
import 'repetition_repository.dart';

class DriftRepetitionRepository implements RepetitionRepository {
  DriftRepetitionRepository(this._db, this._data);

  final AppDatabase _db;
  final DataRepository _data;
  final _uuid = const Uuid();

  @override
  Stream<RepetitionContainer?> watchContainerForChat(String chatId) {
    const sql = '''
      SELECT rc.*
      FROM repetition_containers rc
      JOIN chat_data_links l ON l.data_item_id = rc.data_item_id
      WHERE l.chat_id = ?
      LIMIT 1
    ''';
    return _db
        .customSelect(
          sql,
          variables: [Variable.withString(chatId)],
          readsFrom: {_db.repetitionContainers, _db.chatDataLinks},
        )
        .watch()
        .map((rows) {
          if (rows.isEmpty) return null;
          return _db.repetitionContainers.map(rows.first.data).toDomain();
        });
  }

  @override
  Stream<RepetitionContainer?> watchContainer(String dataItemId) =>
      (_db.select(_db.repetitionContainers)
            ..where((t) => t.dataItemId.equals(dataItemId)))
          .watchSingleOrNull()
          .map((row) => row?.toDomain());

  @override
  Stream<List<RepeatItem>> watchItems(String containerId) {
    final query = _db.select(_db.repeatItems)
      ..where((t) => t.containerId.equals(containerId))
      ..orderBy([
        (t) => OrderingTerm.asc(t.dueAt),
        (t) => OrderingTerm.asc(t.createdAt),
      ]);
    return query.watch().map(
      (rows) => rows.map((row) => row.toDomain()).toList(),
    );
  }

  @override
  Future<RepetitionContainer?> getContainer(String dataItemId) async {
    final row = await (_db.select(
      _db.repetitionContainers,
    )..where((t) => t.dataItemId.equals(dataItemId))).getSingleOrNull();
    return row?.toDomain();
  }

  @override
  Future<RepetitionContainer?> getContainerForChat(String chatId) async {
    const sql = '''
      SELECT rc.*
      FROM repetition_containers rc
      JOIN chat_data_links l ON l.data_item_id = rc.data_item_id
      WHERE l.chat_id = ?
      LIMIT 1
    ''';
    final rows = await _db
        .customSelect(
          sql,
          variables: [Variable.withString(chatId)],
          readsFrom: {_db.repetitionContainers, _db.chatDataLinks},
        )
        .get();
    if (rows.isEmpty) return null;
    return _db.repetitionContainers.map(rows.first.data).toDomain();
  }

  @override
  Future<RepetitionStats> getStats(String containerId, {DateTime? now}) async {
    final items = await (_db.select(
      _db.repeatItems,
    )..where((t) => t.containerId.equals(containerId))).get();
    final at = now ?? DateTime.now();
    var due = 0;
    var fresh = 0;
    var learned = 0;
    for (final item in items) {
      if (!item.dueAt.isAfter(at)) due++;
      if (item.state == RepeatState.fresh.id) fresh++;
      if (item.state == RepeatState.learned.id) learned++;
    }
    return RepetitionStats(
      total: items.length,
      due: due,
      fresh: fresh,
      learned: learned,
    );
  }

  @override
  Future<String> createContainer({
    required String title,
    String? description,
    String? content,
    List<String> tags = const [],
    RepetitionScheduling scheduling = RepetitionScheduling.srs,
    int manualIntervalDays = 1,
    int dailyLimit = 20,
  }) async {
    final trimmed = content?.trim();
    final parsed = trimmed == null || trimmed.isEmpty
        ? const <(String, String)>[]
        : DataImportService.parsePairs(trimmed);
    if (trimmed != null && trimmed.isNotEmpty && parsed.isEmpty) {
      throw const FormatException('Нет карточек в формате «вопрос — ответ»');
    }
    final normalized = parsed.isEmpty
        ? null
        : parsed.map((pair) => '${pair.$1} — ${pair.$2}').join('\n');
    final id = await _data.add(
      type: DataType.card,
      title: title,
      description: description,
      content: normalized,
      tags: tags,
    );
    final now = DateTime.now();
    await _db.transaction(() async {
      await _db
          .into(_db.repetitionContainers)
          .insert(
            RepetitionContainersCompanion.insert(
              dataItemId: id,
              scheduling: Value(scheduling.id),
              manualIntervalDays: Value(_clampInterval(manualIntervalDays)),
              dailyLimit: Value(_clampLimit(dailyLimit)),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _insertPairs(id, parsed, now: now);
    });
    return id;
  }

  @override
  Future<int> ensureContainer(String dataItemId) async {
    final existing = await getContainer(dataItemId);
    final item = await (_db.select(
      _db.dataItems,
    )..where((t) => t.id.equals(dataItemId))).getSingleOrNull();
    if (item == null) {
      throw StateError('Объект «Данных» не найден');
    }
    if (existing != null) {
      return (await (_db.select(
        _db.repeatItems,
      )..where((t) => t.containerId.equals(dataItemId))).get()).length;
    }
    final now = DateTime.now();
    final parsed = item.content == null
        ? const <(String, String)>[]
        : DataImportService.parsePairs(item.content!);
    await _db.transaction(() async {
      await _db
          .into(_db.repetitionContainers)
          .insert(
            RepetitionContainersCompanion.insert(
              dataItemId: dataItemId,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _insertPairs(dataItemId, parsed, now: now);
    });
    return parsed.length;
  }

  @override
  Future<int> addPairs(String containerId, List<(String, String)> pairs) async {
    final container = await getContainer(containerId);
    if (container == null) {
      throw StateError('Контейнер повторения не найден');
    }
    final now = DateTime.now();
    final added = await _db.transaction(() async {
      final count = await _insertPairs(containerId, pairs, now: now);
      if (count > 0) {
        final item = await (_db.select(
          _db.dataItems,
        )..where((t) => t.id.equals(containerId))).getSingle();
        final lines = <String>[
          if (item.content != null && item.content!.trim().isNotEmpty)
            item.content!.trim(),
          ...pairs.map((pair) => '${pair.$1} — ${pair.$2}'),
        ];
        await (_db.update(
          _db.dataItems,
        )..where((t) => t.id.equals(containerId))).write(
          DataItemsCompanion(
            content: Value(lines.join('\n')),
            updatedAt: Value(now),
          ),
        );
        await (_db.update(_db.repetitionContainers)
              ..where((t) => t.dataItemId.equals(containerId)))
            .write(RepetitionContainersCompanion(updatedAt: Value(now)));
      }
      return count;
    });
    return added;
  }

  @override
  Future<void> updateSettings({
    required String dataItemId,
    RepetitionScheduling? scheduling,
    int? manualIntervalDays,
    int? dailyLimit,
  }) async {
    final current = await getContainer(dataItemId);
    if (current == null) return;
    await (_db.update(
      _db.repetitionContainers,
    )..where((t) => t.dataItemId.equals(dataItemId))).write(
      RepetitionContainersCompanion(
        scheduling: Value((scheduling ?? current.scheduling).id),
        manualIntervalDays: Value(
          _clampInterval(manualIntervalDays ?? current.manualIntervalDays),
        ),
        dailyLimit: Value(_clampLimit(dailyLimit ?? current.dailyLimit)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<List<RepeatItem>> dueItems(
    String containerId, {
    DateTime? now,
    int? limit,
  }) async {
    final at = now ?? DateTime.now();
    final query = _db.select(_db.repeatItems)
      ..where(
        (t) =>
            t.containerId.equals(containerId) &
            t.dueAt.isSmallerOrEqualValue(at),
      )
      ..orderBy([
        (t) => OrderingTerm.asc(t.dueAt),
        (t) => OrderingTerm.asc(t.createdAt),
      ]);
    if (limit != null && limit > 0) query.limit(limit);
    final rows = await query.get();
    return rows.map((row) => row.toDomain()).toList();
  }

  @override
  Future<RepeatItem> review(
    String itemId,
    RepeatRating rating, {
    DateTime? now,
  }) async {
    final row = await (_db.select(
      _db.repeatItems,
    )..where((t) => t.id.equals(itemId))).getSingleOrNull();
    if (row == null) throw StateError('Карточка не найдена');
    final containerRow = await (_db.select(
      _db.repetitionContainers,
    )..where((t) => t.dataItemId.equals(row.containerId))).getSingleOrNull();
    final container = containerRow?.toDomain();
    final at = now ?? DateTime.now();

    final next = _calculateNext(row.toDomain(), container, rating, at);
    await _db.transaction(() async {
      await (_db.update(
        _db.repeatItems,
      )..where((t) => t.id.equals(itemId))).write(
        RepeatItemsCompanion(
          state: Value(next.state.id),
          dueAt: Value(next.dueAt),
          intervalDays: Value(next.intervalDays),
          ease: Value(next.ease),
          reps: Value(next.reps),
          lapses: Value(next.lapses),
          updatedAt: Value(at),
        ),
      );
      await _db
          .into(_db.reviewLogs)
          .insert(
            ReviewLogsCompanion.insert(
              id: _uuid.v4(),
              itemId: itemId,
              rating: container?.scheduling == RepetitionScheduling.manual
                  ? RepeatRating.good.id
                  : rating.id,
              answeredAt: at,
            ),
          );
      await (_db.update(_db.repetitionContainers)
            ..where((t) => t.dataItemId.equals(row.containerId)))
          .write(RepetitionContainersCompanion(updatedAt: Value(at)));
    });

    final updated = await (_db.select(
      _db.repeatItems,
    )..where((t) => t.id.equals(itemId))).getSingle();
    return updated.toDomain();
  }

  @override
  Future<void> resetProgress(String containerId) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      await _db.customStatement(
        'DELETE FROM review_logs WHERE item_id IN '
        '(SELECT id FROM repeat_items WHERE container_id = ?)',
        [containerId],
      );
      await (_db.update(
        _db.repeatItems,
      )..where((t) => t.containerId.equals(containerId))).write(
        RepeatItemsCompanion(
          state: const Value('new'),
          dueAt: Value(now),
          intervalDays: const Value(0),
          ease: const Value(2.5),
          reps: const Value(0),
          lapses: const Value(0),
          updatedAt: Value(now),
        ),
      );
      await (_db.update(_db.repetitionContainers)
            ..where((t) => t.dataItemId.equals(containerId)))
          .write(RepetitionContainersCompanion(updatedAt: Value(now)));
    });
  }

  Future<int> _insertPairs(
    String containerId,
    List<(String, String)> pairs, {
    required DateTime now,
  }) async {
    if (pairs.isEmpty) return 0;
    final existingRows = await (_db.select(
      _db.repeatItems,
    )..where((t) => t.containerId.equals(containerId))).get();
    final seen = <String>{
      for (final row in existingRows)
        '${row.front.toLowerCase()}\u0000${row.back.toLowerCase()}',
    };
    var added = 0;
    for (final pair in pairs) {
      final front = pair.$1.trim();
      final back = pair.$2.trim();
      if (front.isEmpty || back.isEmpty) continue;
      final key = '${front.toLowerCase()}\u0000${back.toLowerCase()}';
      if (!seen.add(key)) continue;
      await _db
          .into(_db.repeatItems)
          .insert(
            RepeatItemsCompanion.insert(
              id: _uuid.v4(),
              containerId: containerId,
              front: front,
              back: back,
              dueAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );
      added++;
    }
    return added;
  }

  static int _clampInterval(int days) => days.clamp(1, 3650);
  static int _clampLimit(int limit) => limit.clamp(1, 500);

  static _NextRepeat _calculateNext(
    RepeatItem item,
    RepetitionContainer? container,
    RepeatRating rating,
    DateTime now,
  ) {
    if (container?.scheduling == RepetitionScheduling.manual) {
      final interval = _clampInterval(container!.manualIntervalDays);
      return _NextRepeat(
        dueAt: now.add(Duration(days: interval)),
        intervalDays: interval,
        ease: item.ease,
        reps: item.reps + 1,
        lapses: item.lapses,
        state: interval >= 21 ? RepeatState.learned : RepeatState.review,
      );
    }

    var ease = item.ease;
    var interval = item.intervalDays;
    var reps = item.reps;
    var lapses = item.lapses;

    switch (rating) {
      case RepeatRating.again:
        reps = 0;
        interval = 0;
        lapses += 1;
        ease = math.max(1.3, ease - 0.2);
      case RepeatRating.hard:
        reps += 1;
        interval = interval == 0 ? 1 : math.max(1, (interval * 1.2).round());
        ease = math.max(1.3, ease - 0.15);
      case RepeatRating.good:
        reps += 1;
        if (interval == 0) {
          interval = 1;
        } else if (interval == 1) {
          interval = 3;
        } else {
          interval = math.max(1, (interval * ease).round());
        }
      case RepeatRating.easy:
        reps += 1;
        interval = interval == 0
            ? 3
            : math.max(1, (interval * ease * 1.3).round());
        ease = math.min(3.0, ease + 0.15);
    }

    final dueAt = rating == RepeatRating.again
        ? now.add(const Duration(minutes: 10))
        : now.add(Duration(days: interval));
    final state = rating == RepeatRating.again
        ? RepeatState.learning
        : (interval >= 21
              ? RepeatState.learned
              : (reps <= 1 ? RepeatState.learning : RepeatState.review));

    return _NextRepeat(
      dueAt: dueAt,
      intervalDays: interval,
      ease: ease,
      reps: reps,
      lapses: lapses,
      state: state,
    );
  }
}

class _NextRepeat {
  const _NextRepeat({
    required this.dueAt,
    required this.intervalDays,
    required this.ease,
    required this.reps,
    required this.lapses,
    required this.state,
  });

  final DateTime dueAt;
  final int intervalDays;
  final double ease;
  final int reps;
  final int lapses;
  final RepeatState state;
}

extension RepetitionContainerRowX on RepetitionContainerRow {
  RepetitionContainer toDomain() => RepetitionContainer(
    dataItemId: dataItemId,
    scheduling: RepetitionScheduling.fromId(scheduling),
    manualIntervalDays: manualIntervalDays,
    dailyLimit: dailyLimit,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

extension RepeatItemRowX on RepeatItemRow {
  RepeatItem toDomain() => RepeatItem(
    id: id,
    containerId: containerId,
    front: front,
    back: back,
    state: RepeatState.fromId(state),
    dueAt: dueAt,
    intervalDays: intervalDays,
    ease: ease,
    reps: reps,
    lapses: lapses,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
