import 'package:flutter/widgets.dart';
import 'package:jiffy/jiffy.dart';
import 'package:planbook_api/entity/task_entity.dart';

typedef TaskTimeBlockSelectionId = ({
  String taskId,
  Jiffy? occurrenceAt,
  Jiffy? dayStart,
});

/// 同一页面只选中一个块，跨天的定时任务按日区分选中的片段。
class TaskTimeBlockSelection
    extends InheritedNotifier<ValueNotifier<TaskTimeBlockSelectionId?>> {
  const TaskTimeBlockSelection({
    required ValueNotifier<TaskTimeBlockSelectionId?> selection,
    required super.child,
    super.key,
  }) : super(notifier: selection);

  static TaskTimeBlockSelection of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TaskTimeBlockSelection>()!;

  bool isSelected(TaskEntity task, {Jiffy? dayStart}) =>
      notifier!.value == _id(task, dayStart);

  void selectOrOpen(
    TaskEntity task, {
    required VoidCallback openDetails,
    Jiffy? dayStart,
  }) {
    final id = _id(task, dayStart);
    if (notifier!.value == id) {
      openDetails();
    } else {
      notifier!.value = id;
    }
  }

  bool clear() {
    if (notifier!.value == null) return false;
    notifier!.value = null;
    return true;
  }

  TaskTimeBlockSelectionId _id(TaskEntity task, Jiffy? dayStart) => (
    taskId: task.id,
    occurrenceAt: task.occurrence?.occurrenceAt,
    dayStart: dayStart,
  );
}
