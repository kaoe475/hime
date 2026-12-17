import 'schedule_event.dart';

/// Чистая логика расписания — без Flutter и уведомлений.
class ScheduleTime {
  const ScheduleTime._();

  /// Понедельник = 1, воскресенье = 7 (как в DateTime.weekday).
  static int bitFor(int weekday) => 1 << (weekday - 1);

  static int weekdayMask(Iterable<int> weekdays) =>
      weekdays.fold(0, (mask, day) => mask | bitFor(day));

  static bool isEnabled(int mask, int weekday) => mask & bitFor(weekday) != 0;

  static DateTime? nextTrigger(ScheduleEvent event, DateTime now) {
    if (!event.enabled) return null;

    final time = timeOf(event);
    final oneOff = event.oneOffDate;
    if (oneOff != null) {
      final candidate = DateTime(
        oneOff.year,
        oneOff.month,
        oneOff.day,
        time.hour,
        time.minute,
      );
      return candidate.isAfter(now) ? candidate : null;
    }

    if (event.weekdaysMask == 0) return null;

    for (var offset = 0; offset <= 7; offset++) {
      final date = DateTime(
        now.year,
        now.month,
        now.day,
      ).add(Duration(days: offset));
      if (!isEnabled(event.weekdaysMask, date.weekday)) continue;
      final candidate = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      if (candidate.isAfter(now)) return candidate;
    }
    return null;
  }

  /// Ближайшее срабатывание для конкретного дня недели — нужно для
  /// еженедельных уведомлений (по одному на каждый выбранный день).
  static DateTime? nextForWeekday(
    ScheduleEvent event,
    DateTime now,
    int weekday,
  ) {
    if (!event.enabled || !isEnabled(event.weekdaysMask, weekday)) return null;
    final time = timeOf(event);
    for (var offset = 0; offset <= 7; offset++) {
      final date = DateTime(
        now.year,
        now.month,
        now.day,
      ).add(Duration(days: offset));
      if (date.weekday != weekday) continue;
      final candidate = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      if (candidate.isAfter(now)) return candidate;
    }
    return null;
  }

  static DateTime timeOf(ScheduleEvent event) =>
      DateTime(2000, 1, 1, event.timeMinutes ~/ 60, event.timeMinutes % 60);

  static int? parseTime(String input) {
    final parts = input.trim().split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return hour * 60 + minute;
  }

  /// Срабатывания в полуинтервале `(after, until]`.
  static List<DateTime> occurrencesBetween(
    ScheduleEvent event,
    DateTime after,
    DateTime until, {
    int limit = 30,
  }) {
    if (!event.enabled || !until.isAfter(after) || limit <= 0) return const [];
    final time = timeOf(event);
    final result = <DateTime>[];

    final oneOff = event.oneOffDate;
    if (oneOff != null) {
      final candidate = DateTime(
        oneOff.year,
        oneOff.month,
        oneOff.day,
        time.hour,
        time.minute,
      );
      if (candidate.isAfter(after) && !candidate.isAfter(until)) {
        result.add(candidate);
      }
      return result;
    }

    if (event.weekdaysMask == 0) return const [];
    var day = DateTime(after.year, after.month, after.day);
    final last = DateTime(until.year, until.month, until.day);
    while (!day.isAfter(last) && result.length < limit) {
      if (isEnabled(event.weekdaysMask, day.weekday)) {
        final candidate = DateTime(
          day.year,
          day.month,
          day.day,
          time.hour,
          time.minute,
        );
        if (candidate.isAfter(after) && !candidate.isAfter(until)) {
          result.add(candidate);
        }
      }
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return result;
  }

  static String formatTime(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';

  static List<int> weekdaysOf(int mask) => [
    for (var day = 1; day <= 7; day++)
      if (isEnabled(mask, day)) day,
  ];
}
