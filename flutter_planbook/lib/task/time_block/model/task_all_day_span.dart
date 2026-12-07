import 'package:jiffy/jiffy.dart';
import 'package:planbook_api/entity/task_entity.dart';

/// 全天任务在日期轴上的占用范围。
typedef TaskAllDaySpan = ({Jiffy startAt, Jiffy endAt});

TaskAllDaySpan? taskAllDaySpan(TaskEntity task) {
  if (!task.isAllDay || task.parentId != null) return null;
  final start = task.startAt?.toLocal();
  if (start == null) return null;
  final end = task.endAt?.toLocal();
  if (end != null && end.isAfter(start)) {
    return (startAt: start, endAt: end);
  }
  return _allDaySpan(start);
}

TaskAllDaySpan allDaySpanForDrop(TaskEntity task, Jiffy day) {
  return taskAllDaySpan(task)?.moveTo(day) ?? _allDaySpan(day);
}

TaskAllDaySpan _allDaySpan(Jiffy day) => (
  startAt: day.startOf(Unit.day),
  endAt: day.endOf(Unit.day),
);

int weekDayDistance(Jiffy from, Jiffy to) {
  DateTime date(Jiffy value) =>
      DateTime.utc(value.year, value.month, value.date);
  return date(to).difference(date(from)).inDays;
}

// 按日历日期移动，跨夏令时切换时仍保留本地钟点。
Jiffy shiftWeekDay(Jiffy value, int days) => days == 0
    ? value
    : Jiffy.parseFromDateTime(value.dateTime.copyWith(day: value.date + days));

extension TaskAllDaySpanDates on TaskAllDaySpan {
  Jiffy get firstDay => startAt.startOf(Unit.day);

  // 午夜结束时，结束日的 00:00 属于边界，不占用结束日。
  Jiffy get lastDay => endAt.subtract(microseconds: 1).startOf(Unit.day);

  bool occupies(Jiffy day) =>
      !day.isBefore(firstDay, unit: Unit.day) &&
      !day.isAfter(lastDay, unit: Unit.day);

  TaskAllDaySpan moveTo(Jiffy day) {
    final offset = weekDayDistance(firstDay, day);
    return (
      startAt: shiftWeekDay(startAt, offset),
      endAt: shiftWeekDay(endAt, offset),
    );
  }

  TaskAllDaySpan resizeTo(Jiffy day, {required bool fromStart}) {
    if (fromStart) {
      final target = day.isAfter(lastDay) ? lastDay : day;
      var start = shiftWeekDay(startAt, weekDayDistance(firstDay, target));
      if (!start.isBefore(endAt)) start = shiftWeekDay(start, -1);
      return (startAt: start, endAt: endAt);
    }

    final target = day.isBefore(firstDay) ? firstDay : day;
    var end = shiftWeekDay(endAt, weekDayDistance(lastDay, target));
    if (!end.isAfter(startAt)) end = shiftWeekDay(end, 1);
    return (startAt: startAt, endAt: end);
  }
}
