import 'dart:math' as math;

import 'package:app_hub_duo/app_hub_duo.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/task/list/bloc/task_list_bloc.dart';
import 'package:flutter_planbook/task/list/view/task_drag_operation.dart';
import 'package:flutter_planbook/task/list/view/task_drag_target.dart';
import 'package:flutter_planbook/task/time_block/bloc/task_time_block_bloc.dart';
import 'package:flutter_planbook/task/time_block/model/task_all_day_span.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_layout_item.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_metrics.dart';
import 'package:flutter_planbook/task/time_block/view/task_all_day_task_strip.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_auto_scroller.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_current_time_line.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_demo_banner.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_drag_indicator.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_grid.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_item.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_labels.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_page.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_selection.dart';
import 'package:flutter_planbook/task/week/model/task_week_day_color.dart';
import 'package:flutter_planbook/task/week/view/task_week_day_badge.dart';
import 'package:jiffy/jiffy.dart';
import 'package:planbook_api/entity/task_entity.dart';

const _compactColumnWidth = 72.0;

typedef _WeekDropPosition = ({int column, int minutes});
typedef _StripResize = ({
  TaskEntity task,
  TaskAllDaySpan original,
  TaskAllDaySpan preview,
  bool fromStart,
});

class TaskWeekTimeBlockView extends StatefulWidget {
  const TaskWeekTimeBlockView({
    required this.weekDays,
    required this.isDemo,
    required this.hasSourcePanel,
    super.key,
  });

  final List<Jiffy> weekDays;
  final bool isDemo;
  final bool hasSourcePanel;

  @override
  State<TaskWeekTimeBlockView> createState() => _TaskWeekTimeBlockViewState();
}

class _TaskWeekTimeBlockViewState extends State<TaskWeekTimeBlockView> {
  static const _minDayWidthWithSourcePanel = 64.0;

  final _columnsController = ScrollController(keepScrollOffset: false);
  final _timeController = ScrollController(
    initialScrollOffset: 8 * TaskTimeBlockMetrics.hourHeight,
  );
  final GlobalKey _columnsViewportKey = GlobalKey();
  final GlobalKey _stripViewportKey = GlobalKey();
  late List<GlobalKey> _columnKeys;
  late final TaskTimeBlockAutoScroller _autoScroller;
  final _hover = ValueNotifier<_WeekDropPosition?>(null);
  final _selection = ValueNotifier<TaskTimeBlockSelectionId?>(null);
  final _allDayTasksByDay = <Jiffy, List<TaskEntity>>{};
  final _allDayTasks = ValueNotifier<List<TaskEntity>>(const []);
  final _stripHover = ValueNotifier<int?>(null);
  final _stripResize = ValueNotifier<_StripResize?>(null);
  int _stripGrabOffset = 0;
  TaskEntity? _stripDraggedTask;

  @override
  void initState() {
    super.initState();
    _columnKeys = _buildColumnKeys();
    _autoScroller = TaskTimeBlockAutoScroller(
      _timeController,
      horizontalController: _columnsController,
    );
    WidgetsBinding.instance.addPostFrameCallback(_scrollToCurrentTime);
  }

  @override
  void didUpdateWidget(TaskWeekTimeBlockView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final weekChanged = oldWidget.weekDays.first != widget.weekDays.first;
    final columnCountChanged =
        oldWidget.weekDays.length != widget.weekDays.length;
    if (weekChanged || columnCountChanged) {
      _columnKeys = _buildColumnKeys();
    }
    if (weekChanged ||
        columnCountChanged ||
        oldWidget.isDemo != widget.isDemo) {
      _selection.value = null;
      _allDayTasksByDay.clear();
      _allDayTasks.value = const [];
    }
    if (weekChanged ||
        columnCountChanged ||
        oldWidget.isDemo != widget.isDemo ||
        oldWidget.hasSourcePanel != widget.hasSourcePanel) {
      _clearHover();
      _stripResize.value = null;
      _endStripDrag();
    }
    if (weekChanged) {
      WidgetsBinding.instance.addPostFrameCallback(_scrollToCurrentTime);
    }
  }

  @override
  void dispose() {
    _autoScroller.dispose();
    _columnsController.dispose();
    _timeController.dispose();
    _hover.dispose();
    _selection.dispose();
    _allDayTasks.dispose();
    _stripHover.dispose();
    _stripResize.dispose();
    super.dispose();
  }

  bool _containsToday(Jiffy today) =>
      widget.weekDays.any((day) => day.isSame(today, unit: Unit.day));

  List<GlobalKey> _buildColumnKeys() => [
    for (final _ in widget.weekDays) GlobalKey(),
  ];

  void _updateAllDayTasks(Jiffy day, List<TaskEntity> tasks) {
    if (widget.isDemo || !widget.weekDays.contains(day)) return;
    final next = tasks
        .where((task) => taskAllDaySpan(task)?.occupies(day) ?? false)
        .toList();
    if (listEquals(_allDayTasksByDay[day] ?? const [], next)) return;
    _allDayTasksByDay.remove(day);
    _allDayTasksByDay[day] = next;

    // 每天复用已有任务流，同一任务或重复任务实例只绘制一次。
    final unique = <(String, Jiffy?), TaskEntity>{};
    for (final task in _allDayTasksByDay.values.expand((tasks) => tasks)) {
      unique[(task.id, task.occurrence?.occurrenceAt)] = task;
    }
    final updated = unique.values.toList();
    if (!listEquals(_allDayTasks.value, updated)) {
      _allDayTasks.value = updated;
    }
  }

  _WeekDropPosition? _dropPosition(Offset feedbackOffset, double dayWidth) {
    final viewport = _columnsViewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox) return null;

    // 日期列按触点命中，时间继续按拖动卡片的顶边对齐。
    final pointer = _autoScroller.pointerPosition ?? feedbackOffset;
    final column = _columnAt(viewport, pointer, dayWidth);
    if (column == null) return null;
    final y = viewport.globalToLocal(feedbackOffset).dy;
    return (
      column: column,
      minutes: TaskTimeBlockMetrics.snapMinutesFromLocalDy(y),
    );
  }

  int? _columnAt(RenderBox viewport, Offset pointer, double dayWidth) {
    if (!_columnsController.hasClients || dayWidth <= 0) return null;
    final position = _columnsController.position;
    final x = viewport.globalToLocal(pointer).dx;
    final fromStart = position.axisDirection == AxisDirection.left
        ? viewport.size.width - x
        : x;
    return ((fromStart + position.pixels) / dayWidth).floor().clamp(
      0,
      widget.weekDays.length - 1,
    );
  }

  int? _stripColumnAt(Offset pointer, double dayWidth) {
    final viewport = _stripViewportKey.currentContext?.findRenderObject();
    return viewport is RenderBox
        ? _columnAt(viewport, pointer, dayWidth)
        : null;
  }

  void _clearHover() {
    _autoScroller.stop();
    _hover.value = null;
    _stripHover.value = null;
  }

  void _saveStripSpan(TaskEntity task, TaskAllDaySpan span) {
    if ((task.startAt?.isSame(span.startAt) ?? false) &&
        (task.endAt?.isSame(span.endAt) ?? false) &&
        task.isAllDay) {
      return;
    }
    final column = weekDayDistance(widget.weekDays.first, span.firstDay).clamp(
      0,
      _columnKeys.length - 1,
    );
    _columnKeys[column].currentContext?.read<TaskListBloc>().add(
      TaskListTaskTimeBlocked(
        task: task,
        startAt: span.startAt,
        endAt: span.endAt,
        isAllDay: true,
      ),
    );
  }

  void _startStripDrag(TaskEntity task, TaskAllDaySpan span, double dayWidth) {
    final pointer = _autoScroller.pointerPosition;
    final column = pointer == null ? null : _stripColumnAt(pointer, dayWidth);
    _stripDraggedTask = task;
    _stripGrabOffset = column == null
        ? 0
        : weekDayDistance(span.firstDay, widget.weekDays[column]);
  }

  void _endStripDrag() {
    _stripDraggedTask = null;
    _stripGrabOffset = 0;
  }

  void _startStripResize(TaskEntity task, {required bool fromStart}) {
    final span = taskAllDaySpan(task);
    if (span == null) return;
    _stripResize.value = (
      task: task,
      original: span,
      preview: span,
      fromStart: fromStart,
    );
  }

  void _updateStripResize(Offset pointer, double dayWidth) {
    void update(Offset offset) {
      final resize = _stripResize.value;
      final column = _stripColumnAt(offset, dayWidth);
      if (resize == null || column == null) return;
      _stripResize.value = (
        task: resize.task,
        original: resize.original,
        preview: resize.original.resizeTo(
          widget.weekDays[column],
          fromStart: resize.fromStart,
        ),
        fromStart: resize.fromStart,
      );
    }

    update(pointer);
    _autoScroller.update(
      feedbackOffset: pointer,
      bottomInset: 0,
      scrollVertically: false,
      onScroll: (offset) => update(_autoScroller.pointerPosition ?? offset),
    );
  }

  void _finishStripResize({bool save = false}) {
    final resize = _stripResize.value;
    _stripResize.value = null;
    _autoScroller.stop();
    if (save && resize != null && resize.preview != resize.original) {
      _saveStripSpan(resize.task, resize.preview);
    }
  }

  void _dropTask(DragTargetDetails<TaskEntity> details, double dayWidth) {
    final drop = _dropPosition(details.offset, dayWidth);
    _clearHover();
    if (drop == null) return;
    if (widget.isDemo) {
      context.router.push(const AppPurchasesRoute());
      return;
    }
    final columnContext = _columnKeys[drop.column].currentContext;
    if (columnContext == null) return;
    _selection.value = null;
    final startAt = widget.weekDays[drop.column]
        .startOf(Unit.day)
        .add(
          minutes: drop.minutes,
        );
    columnContext.read<TaskListBloc>().add(
      TaskListTaskTimeBlocked(
        task: details.data,
        startAt: startAt,
        endAt: startAt.add(minutes: resolveTaskDurationMinutes(details.data)),
      ),
    );
  }

  void _scrollToCurrentTime(Duration _) {
    if (!mounted || !_timeController.hasClients) return;
    final today = Jiffy.now();
    if (!_containsToday(today)) return;

    final top = TaskTimeBlockState.initial(date: today).currentTimeTop;
    if (top == null) return;
    final position = _timeController.position;
    final target =
        (TaskTimeBlockMetrics.gridTopExtraHeight +
                top -
                position.viewportDimension / 3)
            .clamp(0.0, position.maxScrollExtent);
    _timeController.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final today = Jiffy.now();
    final bottomInset =
        duoBottomBarReserve(context) + MediaQuery.paddingOf(context).bottom;

    return TaskTimeBlockSelection(
      selection: _selection,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewportWidth = math.max<double>(
            0,
            constraints.maxWidth - TaskTimeBlockMetrics.timeLabelWidth,
          );
          final dayWidth = math.max(
            widget.hasSourcePanel ? _minDayWidthWithSourcePanel : 0.0,
            viewportWidth / widget.weekDays.length,
          );
          final timeline = Column(
            children: [
              _buildDateHeader(today, dayWidth, viewportWidth),
              _buildAllDayHeader(
                context,
                dayWidth,
                viewportWidth,
                math.min(84, constraints.maxHeight / 4),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _timeController,
                  padding: EdgeInsets.only(
                    bottom: bottomInset + (widget.isDemo ? 56 : 0),
                  ),
                  child: RepaintBoundary(
                    child: _buildTimeGrid(today, dayWidth),
                  ),
                ),
              ),
            ],
          );

          return Stack(
            children: [
              timeline,
              if (widget.isDemo)
                PositionedDirectional(
                  start: 0,
                  end: 8,
                  bottom: bottomInset,
                  child: const AppDemoBanner(),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDateHeader(
    Jiffy today,
    double dayWidth,
    double viewportWidth,
  ) {
    return _buildAlignedHeaderRow(
      dayWidth: dayWidth,
      viewportWidth: viewportWidth,
      child: ValueListenableBuilder(
        valueListenable: _hover,
        builder: (context, hover, _) => Row(
          children: [
            for (final (index, day) in widget.weekDays.indexed)
              SizedBox(
                width: dayWidth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 4,
                  ),
                  child: Center(
                    child: TaskWeekDayBadge(
                      day: day,
                      colorScheme: context.colorSchemeForWeekDay(day),
                      isToday: day.isSame(today, unit: Unit.day),
                      isHighlighted: hover?.column == index,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAllDayHeader(
    BuildContext context,
    double dayWidth,
    double viewportWidth,
    double maxStripHeight,
  ) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_allDayTasks, _stripHover, _stripResize]),
      builder: (context, _) {
        if (dayWidth <= 0 || maxStripHeight <= 0) {
          return const SizedBox.shrink();
        }
        final resize = _stripResize.value;
        final labelStyle = theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildAlignedHeaderRow(
              dayWidth: dayWidth,
              viewportWidth: viewportWidth,
              isStrip: true,
              gutter: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(context.l10n.allDay, style: labelStyle),
                ),
              ),
              child: TaskAllDayTaskStrip(
                days: widget.weekDays,
                dayWidth: dayWidth,
                maxHeight: maxStripHeight,
                tasks: _allDayTasks.value,
                hoveredColumn: _stripHover.value,
                resizePreview: resize == null
                    ? null
                    : (task: resize.task, span: resize.preview),
                onDragStarted: (task, span) =>
                    _startStripDrag(task, span, dayWidth),
                onDragEnded: _endStripDrag,
                resize: (
                  onStarted: _startStripResize,
                  onUpdated: (pointer) => _updateStripResize(pointer, dayWidth),
                  onEnded: () => _finishStripResize(save: true),
                  onCancelled: _finishStripResize,
                ),
              ),
            ),
            Divider(height: 1, thickness: 1, color: theme.dividerColor),
          ],
        );
      },
    );
  }

  Widget _buildAlignedHeaderRow({
    required double dayWidth,
    required double viewportWidth,
    required Widget child,
    Widget? gutter,
    bool isStrip = false,
  }) {
    final contentWidth = dayWidth * widget.weekDays.length;
    final maxOffset = math.max<double>(0, contentWidth - viewportWidth);
    final direction = Directionality.of(context) == TextDirection.ltr ? -1 : 1;
    final viewport = ClipRect(
      child: OverflowBox(
        alignment: AlignmentDirectional.centerStart,
        minWidth: contentWidth,
        maxWidth: contentWidth,
        fit: OverflowBoxFit.deferToChild,
        child: ListenableBuilder(
          listenable: _columnsController,
          builder: (context, child) => Transform.translate(
            offset: Offset(
              direction * _dateHeaderOffset(viewportWidth, maxOffset),
              0,
            ),
            child: child,
          ),
          child: RepaintBoundary(child: child),
        ),
      ),
    );
    return Row(
      children: [
        SizedBox(width: TaskTimeBlockMetrics.timeLabelWidth, child: gutter),
        Expanded(
          child: isStrip ? _buildStripTarget(viewport, dayWidth) : viewport,
        ),
      ],
    );
  }

  Widget _buildStripTarget(Widget child, double dayWidth) {
    void updateHover(Offset offset) {
      _stripHover.value = _stripColumnAt(
        _autoScroller.pointerPosition ?? offset,
        dayWidth,
      );
    }

    return TaskDragTarget(
      key: _stripViewportKey,
      // 投放成功后由任务流刷新侧栏，保存失败时源任务仍可重试。
      operation: null,
      onMove: (details) {
        updateHover(details.offset);
        _autoScroller.update(
          feedbackOffset: details.offset,
          bottomInset: 0,
          scrollVertically: false,
          onScroll: updateHover,
          onPointerMove: updateHover,
        );
      },
      onLeave: (_) => _clearHover(),
      onAcceptWithDetails: (details) {
        final column = _stripColumnAt(
          _autoScroller.pointerPosition ?? details.offset,
          dayWidth,
        );
        _clearHover();
        if (column == null) return;
        if (widget.isDemo) {
          context.router.push(const AppPurchasesRoute());
          return;
        }
        final grabOffset = identical(details.data, _stripDraggedTask)
            ? _stripGrabOffset
            : 0;
        final startDay = shiftWeekDay(widget.weekDays[column], -grabOffset);
        _selection.value = null;
        _saveStripSpan(
          details.data,
          allDaySpanForDrop(details.data, startDay),
        );
      },
      child: child,
    );
  }

  double _dateHeaderOffset(double viewportWidth, double maxOffset) {
    if (!widget.hasSourcePanel ||
        maxOffset == 0 ||
        !_columnsController.hasClients) {
      return 0;
    }
    final position = _columnsController.position;
    // 侧栏或窗口尺寸变化时，表头先按新的视口约束落位。
    return position.hasViewportDimension &&
            position.viewportDimension == viewportWidth
        ? position.pixels
        : position.pixels.clamp(0.0, maxOffset);
  }

  Widget _buildTimeGrid(Jiffy today, double dayWidth) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TaskTimeBlockLabels(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(
                  top: TaskTimeBlockMetrics.gridTopExtraHeight,
                ),
                child: _buildScrollableColumns(dayWidth),
              ),
            ),
          ],
        ),
        // 时刻标签在固定的时间轴上，横滑日期列时仍然可见。
        if (_containsToday(today))
          BlocProvider(
            key: ValueKey(today.startOf(Unit.day)),
            create: (_) =>
                TaskTimeBlockBloc(date: today)
                  ..add(const TaskTimeBlockStarted()),
            child: const TaskTimeBlockCurrentTimeOverlay(),
          ),
        ValueListenableBuilder(
          valueListenable: _hover,
          builder: (context, hover, _) => hover == null
              ? const SizedBox.shrink()
              : TaskTimeBlockDragIndicator(
                  minutes: hover.minutes,
                  label: TaskTimeBlockMetrics.formatMinutes(hover.minutes),
                  showLine: false,
                ),
        ),
      ],
    );
  }

  Widget _buildScrollableColumns(double dayWidth) {
    void updateHover(Offset offset) {
      _hover.value = _dropPosition(offset, dayWidth);
    }

    return Stack(
      children: [
        // 整点横线在日期列下面绘制一次，横向滚动时保持固定。
        const TaskTimeBlockGrid(),
        Positioned.fill(
          // 整个视口共用一个目标，停着拖动时也能投到新滚出的日期列。
          child: TaskDragTarget(
            key: _columnsViewportKey,
            operation: widget.isDemo ? null : TaskDragOperation.move,
            onMove: (details) {
              updateHover(details.offset);
              _autoScroller.update(
                feedbackOffset: details.offset,
                bottomInset:
                    duoBottomBarReserve(context) +
                    MediaQuery.paddingOf(context).bottom,
                onScroll: updateHover,
                onPointerMove: updateHover,
              );
            },
            onLeave: (_) => _clearHover(),
            onAcceptWithDetails: (details) => _dropTask(details, dayWidth),
            child: SingleChildScrollView(
              controller: _columnsController,
              physics: widget.hasSourcePanel
                  ? null
                  : const NeverScrollableScrollPhysics(),
              scrollDirection: Axis.horizontal,
              child: RepaintBoundary(
                child: Row(
                  children: [
                    for (final (index, day) in widget.weekDays.indexed)
                      _buildDayScope(index, day, dayWidth),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDayScope(int index, Jiffy day, double dayWidth) {
    final column = _DayColumn(
      key: _columnKeys[index],
      index: index,
      width: dayWidth,
      isDemo: widget.isDemo,
      hover: _hover,
    );
    return TaskTimeBlockDayScope(
      key: ValueKey(day.dateTime),
      date: day,
      isDemo: widget.isDemo,
      startClock: false,
      useWeekDemo: true,
      child: widget.isDemo
          ? column
          : BlocListener<TaskListBloc, TaskListState>(
              listenWhen: (previous, current) =>
                  previous.tasks != current.tasks,
              listener: (_, state) => _updateAllDayTasks(day, state.tasks),
              child: column,
            ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.index,
    required this.width,
    required this.isDemo,
    required this.hover,
    super.key,
  });

  final int index;
  final double width;
  final bool isDemo;
  final ValueListenable<_WeekDropPosition?> hover;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<TaskTimeBlockBloc>();
    return SizedBox(
      width: width,
      height: TaskTimeBlockMetrics.gridHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
          ),
        ),
        child:
            BlocSelector<
              TaskTimeBlockBloc,
              TaskTimeBlockState,
              List<TaskTimeBlockLayoutItem>
            >(
              selector: (state) => state.items,
              builder: (context, items) => Stack(
                fit: StackFit.expand,
                children: [
                  TaskTimeBlockAddArea(
                    dayStart: bloc.state.dayStart,
                    isDemo: isDemo,
                  ),
                  for (final item in items)
                    TaskTimeBlockItem(
                      key: ValueKey((item.task.id, item.task.occurrenceAt)),
                      item: item,
                      dayStart: bloc.state.dayStart,
                      parentWidth: width,
                      isDemo: isDemo,
                      isCompact: width * item.widthFactor < _compactColumnWidth,
                    ),
                  ValueListenableBuilder(
                    valueListenable: hover,
                    builder: (context, position, _) =>
                        position != null && position.column == index
                        ? _DayDropPreview(minutes: position.minutes)
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
      ),
    );
  }
}

class _DayDropPreview extends StatelessWidget {
  const _DayDropPreview({required this.minutes});

  final int minutes;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final top = TaskTimeBlockMetrics.topFromMinutes(minutes);
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: color.withValues(alpha: 0.12)),
          Positioned(
            top: math.max(0, top - 1),
            left: 0,
            right: 0,
            height: 2,
            child: ColoredBox(color: color),
          ),
        ],
      ),
    );
  }
}
