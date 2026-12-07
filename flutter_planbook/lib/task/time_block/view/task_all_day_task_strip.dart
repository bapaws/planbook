import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/core/model/task_entity_x.dart';
import 'package:flutter_planbook/core/model/task_priority_x.dart';
import 'package:flutter_planbook/root/task/bloc/root_task_bloc.dart';
import 'package:flutter_planbook/task/list/view/task_drag_operation.dart';
import 'package:flutter_planbook/task/list/view/task_drag_to_day.dart';
import 'package:flutter_planbook/task/time_block/model/task_all_day_span.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_completion_button.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_selection.dart';
import 'package:jiffy/jiffy.dart';
import 'package:planbook_api/entity/task_entity.dart';

typedef TaskAllDayResize = ({
  void Function(TaskEntity task, {required bool fromStart}) onStarted,
  ValueChanged<Offset> onUpdated,
  VoidCallback onEnded,
  VoidCallback onCancelled,
});

const _chipTextInset = 10.0;
const _chipTrailingInset = 4.0;
const _chipSpacing = 6.0;
const _minChipWidth = 120.0;

TextStyle? _titleStyle(BuildContext context) =>
    Theme.of(context).textTheme.labelSmall
        ?.copyWith(fontWeight: FontWeight.w600);

/// 在日期列上显示全天任务，并将重叠的日期范围放到不同行。
class TaskAllDayTaskStrip extends StatelessWidget {
  const TaskAllDayTaskStrip({
    required this.days,
    required this.dayWidth,
    required this.maxHeight,
    required this.tasks,
    this.wrapChips = false,
    this.onDragStarted,
    this.onDragEnded,
    this.resize,
    this.hoveredColumn,
    this.resizePreview,
    super.key,
  });

  final List<Jiffy> days;
  final double dayWidth;
  final double maxHeight;
  final List<TaskEntity> tasks;
  final bool wrapChips;
  final int? hoveredColumn;
  final ({TaskEntity task, TaskAllDaySpan span})? resizePreview;
  final void Function(TaskEntity task, TaskAllDaySpan span)? onDragStarted;
  final VoidCallback? onDragEnded;
  final TaskAllDayResize? resize;

  static const _rowHeight = 28.0;
  static const _inset = 3.0;

  @override
  Widget build(BuildContext context) {
    if (dayWidth <= 0 || maxHeight <= 0) return const SizedBox.shrink();
    final selection = TaskTimeBlockSelection.of(context);
    final spans =
        <({TaskEntity task, TaskAllDaySpan span, int start, int end})>[];
    for (final task in tasks) {
      final span = taskAllDaySpan(task);
      if (span == null) continue;
      final preview = resizePreview;
      final display =
          preview != null &&
              preview.task.id == task.id &&
              preview.task.occurrence?.occurrenceAt ==
                  task.occurrence?.occurrenceAt
          ? preview.span
          : span;
      final start = days.indexWhere(display.occupies);
      if (start >= 0) {
        spans.add((
          task: task,
          span: span,
          start: start,
          end: days.lastIndexWhere(display.occupies),
        ));
      }
    }

    spans.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) return byStart;
      final byEnd = b.end.compareTo(a.end);
      if (byEnd != 0) return byEnd;
      return a.task.id.compareTo(b.task.id);
    });

    if (wrapChips) {
      return _buildChips(selection, spans.map((span) => span.task).toList());
    }

    final rowEnds = <int>[];
    final bars = <Widget>[
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: selection.clear,
        ),
      ),
      if (hoveredColumn case final column?)
        PositionedDirectional(
          start: column * dayWidth,
          width: dayWidth,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: ColoredBox(
              color: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.14),
            ),
          ),
        ),
    ];
    for (final span in spans) {
      var row = rowEnds.indexWhere((end) => end < span.start);
      if (row < 0) {
        row = rowEnds.length;
        rowEnds.add(span.end);
      } else {
        rowEnds[row] = span.end;
      }
      bars.add(
        PositionedDirectional(
          key: ValueKey((span.task.id, span.task.occurrence?.occurrenceAt)),
          start: span.start * dayWidth + _inset,
          end: (days.length - 1 - span.end) * dayWidth + _inset,
          top: row * _rowHeight,
          height: _rowHeight - 4,
          child: _AllDayTaskBar(
            task: span.task,
            canResizeStart:
                resize != null &&
                !span.span.firstDay.isBefore(
                  days.first,
                  unit: Unit.day,
                ),
            canResizeEnd:
                resize != null &&
                !span.span.lastDay.isAfter(
                  days.last,
                  unit: Unit.day,
                ),
            onDragStarted: () => onDragStarted?.call(span.task, span.span),
            onDragEnded: onDragEnded,
            resize: resize,
          ),
        ),
      );
    }

    final contentHeight = math.max(1, rowEnds.length) * _rowHeight;
    return SizedBox(
      height: math.min(contentHeight, maxHeight),
      child: SingleChildScrollView(
        primary: false,
        child: SizedBox(
          width: days.length * dayWidth,
          height: contentHeight,
          child: Stack(children: bars),
        ),
      ),
    );
  }

  Widget _buildChips(
    TaskTimeBlockSelection selection,
    List<TaskEntity> tasks,
  ) {
    final innerWidth = math.max<double>(0, dayWidth - 2 * _inset);
    final columns = math.max(
      1,
      ((innerWidth + _chipSpacing) / (_minChipWidth + _chipSpacing)).floor(),
    );

    return GestureDetector(
      // 胶囊之间的留白也保留整行命中范围。
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: selection.clear,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: math.min(_rowHeight, maxHeight),
          maxHeight: maxHeight,
        ),
        child: SizedBox(
          width: dayWidth,
          child: SingleChildScrollView(
            primary: false,
            padding: const EdgeInsets.symmetric(
              horizontal: _inset,
              vertical: 2,
            ),
            child: Column(
              children: [
                for (var start = 0; start < tasks.length; start += columns) ...[
                  if (start > 0) const SizedBox(height: 4),
                  _buildChipRow(
                    tasks.sublist(
                      start,
                      math.min(start + columns, tasks.length),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChipRow(List<TaskEntity> row) => Row(
    children: [
      for (final (index, task) in row.indexed) ...[
        if (index > 0) const SizedBox(width: _chipSpacing),
        Expanded(
          child: _AllDayTaskBar(
            key: ValueKey((task.id, task.occurrence?.occurrenceAt)),
            task: task,
            isChip: true,
          ),
        ),
      ],
    ],
  );
}

class _AllDayTaskBar extends StatelessWidget {
  const _AllDayTaskBar({
    required this.task,
    this.isChip = false,
    this.canResizeStart = false,
    this.canResizeEnd = false,
    this.onDragStarted,
    this.onDragEnded,
    this.resize,
    super.key,
  });

  final TaskEntity task;
  final bool isChip;
  final bool canResizeStart;
  final bool canResizeEnd;
  final VoidCallback? onDragStarted;
  final VoidCallback? onDragEnded;
  final TaskAllDayResize? resize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selection = TaskTimeBlockSelection.of(context);
    final isSelected = selection.isSelected(task);
    final useTagColors = context.select(
      (RootTaskBloc bloc) => bloc.state.useTagColors,
    );
    final priority = task.priority.getColorScheme(context);
    final tag = useTagColors
        ? task.firstTagColorScheme(theme.brightness)
        : null;
    final foreground = tag?.onPrimaryContainer ?? priority.onPrimaryContainer;
    final borderRadius = BorderRadius.circular(isChip ? 99 : 6);

    void openDetails() {
      context.router.push(
        TaskDetailRoute(
          taskId: task.id,
          occurrenceAt: task.occurrence?.occurrenceAt,
        ),
      );
    }

    void onTap() => selection.selectOrOpen(task, openDetails: openDetails);

    Widget handle(TaskAllDayResize gestures, {required bool fromStart}) =>
        PositionedDirectional(
          start: fromStart ? 0 : null,
          end: fromStart ? null : 0,
          top: 0,
          bottom: 0,
          width: 12,
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeColumn,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              onHorizontalDragStart: (_) =>
                  gestures.onStarted(task, fromStart: fromStart),
              onHorizontalDragUpdate: (details) =>
                  gestures.onUpdated(details.globalPosition),
              onHorizontalDragEnd: (_) => gestures.onEnded(),
              onHorizontalDragCancel: gestures.onCancelled,
              child: Center(
                child: Container(
                  height: 10,
                  width: 2,
                  decoration: BoxDecoration(
                    color: foreground,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            ),
          ),
        );

    final draggable = LongPressDraggable<TaskEntity>(
      data: task,
      maxSimultaneousDrags: 1,
      feedback: defaultDragFeedbackBuilder(
        context,
        task,
        theme.colorScheme,
      ),
      onDragStarted: () {
        selection.clear();
        onDragStarted?.call();
      },
      onDragEnd: (_) => onDragEnded?.call(),
      onDragCompleted: TaskDragOperationNotifier.instance.take,
      child: Semantics(
        selected: isSelected,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: isChip
                ? const EdgeInsets.symmetric(
                    horizontal: _chipTextInset,
                    vertical: 5,
                  )
                : EdgeInsetsDirectional.only(
                    start: isSelected && canResizeStart ? 9 : 6,
                    end: isSelected && canResizeEnd ? 9 : 6,
                  ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                task.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _titleStyle(context)?.copyWith(
                  color: foreground,
                  decoration: task.isCompleted
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Material(
      color: tag?.primaryContainer ?? priority.primaryContainer,
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: isChip ? StackFit.loose : StackFit.expand,
        children: [
          if (isChip)
            Row(
              children: [
                Expanded(child: draggable),
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    end: _chipTrailingInset,
                  ),
                  child: TaskTimeBlockCompletionButton(
                    task: task,
                    isCompleted: task.isCompleted,
                    color: foreground,
                  ),
                ),
              ],
            )
          else
            draggable,
          if (isSelected)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: tag?.primary ?? priority.primary),
                    borderRadius: borderRadius,
                  ),
                ),
              ),
            ),
          if (resize case final gestures? when isSelected) ...[
            if (canResizeStart) handle(gestures, fromStart: true),
            if (canResizeEnd) handle(gestures, fromStart: false),
          ],
        ],
      ),
    );
  }
}
