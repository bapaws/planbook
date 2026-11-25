import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/root/home/view/root_home_page.dart';
import 'package:flutter_planbook/task/list/bloc/task_list_bloc.dart';
import 'package:flutter_planbook/task/list/view/task_drag_operation.dart';
import 'package:flutter_planbook/task/list/view/task_drag_target.dart';
import 'package:flutter_planbook/task/time_block/bloc/task_time_block_bloc.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_layout_item.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_metrics.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_auto_scroller.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_current_time_line.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_demo_banner.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_drag_indicator.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_grid.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_item.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_labels.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_page.dart';
import 'package:jiffy/jiffy.dart';

const _compactColumnWidth = 72.0;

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
  late final TaskTimeBlockAutoScroller _autoScroller;
  final _hover = ValueNotifier<({Jiffy day, int minutes, String label})?>(null);

  @override
  void initState() {
    super.initState();
    _autoScroller = TaskTimeBlockAutoScroller(_timeController);
    WidgetsBinding.instance.addPostFrameCallback(_scrollToCurrentTime);
  }

  @override
  void didUpdateWidget(TaskWeekTimeBlockView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final weekChanged = oldWidget.weekDays.first != widget.weekDays.first;
    if (weekChanged || oldWidget.isDemo != widget.isDemo) {
      _autoScroller.stop();
      _hover.value = null;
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
    super.dispose();
  }

  bool _containsToday(Jiffy today) =>
      widget.weekDays.any((day) => day.isSame(today, unit: Unit.day));

  void _updateHover(TaskTimeBlockState state) {
    final minutes = state.hoverMinutes;
    final label = state.hoverLabel;
    if (minutes != null && label != null) {
      _hover.value = (day: state.dayStart, minutes: minutes, label: label);
    } else if (_hover.value?.day == state.dayStart) {
      // 跨列拖动时，旧列的离开事件不能清除新列的落点。
      _hover.value = null;
    }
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
        kRootBottomBarHeight + MediaQuery.paddingOf(context).bottom;

    return LayoutBuilder(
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
            Expanded(
              child: SingleChildScrollView(
                controller: _timeController,
                padding: EdgeInsets.only(
                  bottom: bottomInset + (widget.isDemo ? 56 : 0),
                ),
                child: RepaintBoundary(child: _buildTimeGrid(today, dayWidth)),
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
    );
  }

  Widget _buildDateHeader(Jiffy today, double dayWidth, double viewportWidth) {
    final contentWidth = dayWidth * widget.weekDays.length;
    final maxOffset = math.max<double>(0, contentWidth - viewportWidth);
    final direction = Directionality.of(context) == TextDirection.ltr ? -1 : 1;
    return Row(
      children: [
        const SizedBox(width: TaskTimeBlockMetrics.timeLabelWidth),
        Expanded(
          child: ClipRect(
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
                child: RepaintBoundary(
                  child: Row(
                    children: [
                      for (final day in widget.weekDays)
                        SizedBox(
                          width: dayWidth,
                          child: _DayHeader(
                            day: day,
                            isToday: day.isSame(today, unit: Unit.day),
                            isCompact: dayWidth < _compactColumnWidth,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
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
                  label: hover.label,
                ),
        ),
      ],
    );
  }

  Widget _buildScrollableColumns(double dayWidth) {
    return Stack(
      children: [
        // 整点横线在日期列下面绘制一次，横向滚动时保持固定。
        const TaskTimeBlockGrid(),
        Positioned.fill(
          child: SingleChildScrollView(
            controller: _columnsController,
            physics: widget.hasSourcePanel
                ? null
                : const NeverScrollableScrollPhysics(),
            scrollDirection: Axis.horizontal,
            child: RepaintBoundary(
              child: Row(
                children: [
                  for (final day in widget.weekDays)
                    TaskTimeBlockDayScope(
                      key: ValueKey(day.dateTime),
                      date: day,
                      isDemo: widget.isDemo,
                      startClock: false,
                      useWeekDemo: true,
                      child:
                          BlocListener<TaskTimeBlockBloc, TaskTimeBlockState>(
                            listenWhen: (previous, current) =>
                                previous.hoverMinutes != current.hoverMinutes,
                            listener: (_, state) => _updateHover(state),
                            child: _DayColumn(
                              width: dayWidth,
                              isDemo: widget.isDemo,
                              autoScroller: _autoScroller,
                            ),
                          ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.day,
    required this.isToday,
    required this.isCompact,
  });

  final Jiffy day;
  final bool isToday;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      alignment: Alignment.center,
      color: isToday ? colors.primaryContainer : colors.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Text(
        isCompact ? '${day.E}\n${day.date}' : '${day.E} ${day.Md}',
        semanticsLabel: MaterialLocalizations.of(context).formatFullDate(
          day.dateTime,
        ),
        textAlign: TextAlign.center,
        maxLines: isCompact ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelMedium?.copyWith(
          color: isToday ? colors.onPrimaryContainer : colors.onSurface,
        ),
      ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.width,
    required this.isDemo,
    required this.autoScroller,
  });

  final double width;
  final bool isDemo;
  final TaskTimeBlockAutoScroller autoScroller;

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
        child: Builder(
          builder: (gridContext) {
            int snapMinutes(Offset offset) {
              final box = gridContext.findRenderObject()! as RenderBox;
              return TaskTimeBlockMetrics.snapMinutesFromLocalDy(
                box.globalToLocal(offset).dy,
              );
            }

            void updateHover(Offset offset) {
              if (!gridContext.mounted) return;
              bloc.add(TaskTimeBlockHoverUpdated(snapMinutes(offset)));
            }

            void clearHover() {
              autoScroller.stop(target: bloc);
              bloc.add(const TaskTimeBlockHoverCleared());
            }

            return TaskDragTarget(
              operation: isDemo ? null : TaskDragOperation.move,
              onMove: (details) {
                updateHover(details.offset);
                autoScroller.update(
                  target: bloc,
                  feedbackOffset: details.offset,
                  bottomInset:
                      kRootBottomBarHeight +
                      MediaQuery.paddingOf(context).bottom,
                  onScroll: updateHover,
                );
              },
              onLeave: (_) => clearHover(),
              onAcceptWithDetails: (details) {
                clearHover();
                if (isDemo) {
                  context.router.push(const AppPurchasesRoute());
                  return;
                }
                final startAt = bloc.state.dayStart.add(
                  minutes: snapMinutes(details.offset),
                );
                context.read<TaskListBloc>().add(
                  TaskListTaskTimeBlocked(
                    task: details.data,
                    startAt: startAt,
                    endAt: startAt.add(
                      minutes: resolveTaskDurationMinutes(details.data),
                    ),
                  ),
                );
              },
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
                        for (final item in items)
                          TaskTimeBlockItem(
                            key: ValueKey((
                              item.task.id,
                              item.task.occurrenceAt,
                            )),
                            item: item,
                            dayStart: bloc.state.dayStart,
                            parentWidth: width,
                            isDemo: isDemo,
                            isCompact:
                                width * item.widthFactor < _compactColumnWidth,
                          ),
                      ],
                    ),
                  ),
            );
          },
        ),
      ),
    );
  }
}
