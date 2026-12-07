import 'package:app_hub_duo/app_hub_duo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/task/list/bloc/task_list_bloc.dart';
import 'package:flutter_planbook/task/list/view/task_drag_operation.dart';
import 'package:flutter_planbook/task/list/view/task_drag_target.dart';
import 'package:flutter_planbook/task/list/view/task_list_delete_dialog_listener.dart';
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
import 'package:flutter_planbook/task/time_block/view/task_time_block_selection.dart';
import 'package:jiffy/jiffy.dart';
import 'package:planbook_api/entity/task_entity.dart';

/// 时间块视图
///
/// 布局与时钟数据由 [TaskTimeBlockBloc] 预计算，本组件只负责渲染与手势坐标转换。
class TaskTimeBlockView extends StatefulWidget {
  const TaskTimeBlockView({
    this.isDemo = false,
    super.key,
  });

  /// 是否为演示模式（非会员）
  final bool isDemo;

  @override
  State<TaskTimeBlockView> createState() => _TaskTimeBlockViewState();
}

class _TaskTimeBlockViewState extends State<TaskTimeBlockView> {
  final _scrollController = ScrollController();
  final _selection = ValueNotifier<TaskTimeBlockSelectionId?>(null);
  late final TaskTimeBlockAutoScroller _autoScroller;
  final GlobalKey _gridKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _autoScroller = TaskTimeBlockAutoScroller(_scrollController);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToCurrentTime();
    });
  }

  @override
  void didUpdateWidget(TaskTimeBlockView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isDemo != oldWidget.isDemo) _selection.value = null;
  }

  @override
  void dispose() {
    _autoScroller.dispose();
    _scrollController.dispose();
    _selection.dispose();
    super.dispose();
  }

  /// 打开时滚动到当前时刻附近（约在视口 1/3 处）
  void _scrollToCurrentTime() {
    if (!_scrollController.hasClients) return;

    final top = context.read<TaskTimeBlockBloc>().state.currentTimeTop;
    if (top == null) return;

    final viewport = _scrollController.position.viewportDimension;
    final target =
        (TaskTimeBlockMetrics.gridTopExtraHeight + top - viewport / 3).clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        );
    _scrollController.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final bottomBarHeight =
        duoBottomBarReserve(context) + MediaQuery.of(context).padding.bottom;
    final grid = SingleChildScrollView(
      controller: _scrollController,
      child: SizedBox(
        height:
            (widget.isDemo ? TaskTimeBlockMetrics.hourHeight : 0) +
            TaskTimeBlockMetrics.gridTopExtraHeight +
            TaskTimeBlockMetrics.gridHeight +
            bottomBarHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              children: [
                const TaskTimeBlockLabels(),
                Expanded(
                  child: Column(
                    children: [
                      const SizedBox(
                        height: TaskTimeBlockMetrics.gridTopExtraHeight,
                      ),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          return _TaskTimeBlockGridArea(
                            gridKey: _gridKey,
                            gridWidth: constraints.maxWidth,
                            isDemo: widget.isDemo,
                            onDragMove: _onDragMove,
                            onClearHover: _clearHover,
                            onTaskDropped: _onTaskDropped,
                          );
                        },
                      ),
                      SizedBox(
                        height:
                            (widget.isDemo
                                ? TaskTimeBlockMetrics.hourHeight
                                : 0) +
                            bottomBarHeight,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
            const TaskTimeBlockCurrentTimeOverlay(),
            const _TaskTimeBlockHoverOverlay(),
          ],
        ),
      ),
    );

    final content = LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          _TaskTimeBlockAllDayArea(
            maxHeight: (constraints.maxHeight / 4).clamp(0.0, 84.0),
            isDemo: widget.isDemo,
            onTaskDropped: _onAllDayTaskDropped,
          ),
          Expanded(child: grid),
        ],
      ),
    );

    return TaskTimeBlockSelection(
      selection: _selection,
      child: widget.isDemo
          ? Stack(
              children: [
                content,
                Positioned(
                  bottom: bottomBarHeight,
                  left: 0,
                  right: 8,
                  child: const AppDemoBanner(),
                ),
              ],
            )
          : TaskListDeleteDialogListener(child: content),
    );
  }

  void _onDragMove(DragTargetDetails<TaskEntity> details) {
    _updateHover(details.offset);
    _autoScroller.update(
      feedbackOffset: details.offset,
      bottomInset:
          duoBottomBarReserve(context) + MediaQuery.paddingOf(context).bottom,
      onScroll: _updateHover,
    );
  }

  void _updateHover(Offset offset) {
    final minutes = _snapMinutesFromGlobalOffset(offset);
    if (minutes != null) {
      context.read<TaskTimeBlockBloc>().add(TaskTimeBlockHoverUpdated(minutes));
    }
  }

  void _clearHover() {
    _autoScroller.stop();
    context.read<TaskTimeBlockBloc>().add(const TaskTimeBlockHoverCleared());
  }

  void _onAllDayTaskDropped(TaskEntity task) {
    if (widget.isDemo) {
      context.router.push(const AppPurchasesRoute());
      return;
    }
    _selection.value = null;
    final day = context.read<TaskTimeBlockBloc>().state.dayStart;
    // 已覆盖当天的全天任务原位投放时，保留它的跨天范围。
    if (taskAllDaySpan(task)?.occupies(day) ?? false) return;
    final span = allDaySpanForDrop(task, day);
    context.read<TaskListBloc>().add(
      TaskListTaskTimeBlocked(
        task: task,
        startAt: span.startAt,
        endAt: span.endAt,
        isAllDay: true,
      ),
    );
  }

  void _onTaskDropped(TaskEntity task, Offset offset) {
    _clearHover();
    final minutes = _snapMinutesFromGlobalOffset(offset);
    if (minutes == null) return;

    // 演示模式下任何投放操作都进入付费墙
    if (widget.isDemo) {
      context.router.push(const AppPurchasesRoute());
      return;
    }
    _selection.value = null;

    final startAt = context.read<TaskTimeBlockBloc>().state.dayStart.add(
      minutes: minutes,
    );
    final endAt = startAt.add(minutes: resolveTaskDurationMinutes(task));
    context.read<TaskListBloc>().add(
      TaskListTaskTimeBlocked(
        task: task,
        startAt: startAt,
        endAt: endAt,
      ),
    );
  }

  /// 将全局坐标转为对齐后的分钟数（仅做坐标转换，不处理业务数据）
  int? _snapMinutesFromGlobalOffset(Offset globalOffset) {
    final renderBox = _gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return null;
    final localOffset = renderBox.globalToLocal(globalOffset);
    return TaskTimeBlockMetrics.snapMinutesFromLocalDy(localOffset.dy);
  }
}

class _TaskTimeBlockAllDayArea extends StatelessWidget {
  const _TaskTimeBlockAllDayArea({
    required this.maxHeight,
    required this.isDemo,
    required this.onTaskDropped,
  });

  final double maxHeight;
  final bool isDemo;
  final ValueChanged<TaskEntity> onTaskDropped;

  @override
  Widget build(BuildContext context) {
    final day = context.read<TaskTimeBlockBloc>().state.dayStart;
    if (isDemo) return _buildRow(context, day, const []);
    return BlocSelector<TaskListBloc, TaskListState, List<TaskEntity>>(
      selector: (state) => state.tasks,
      builder: (context, tasks) => _buildRow(context, day, tasks),
    );
  }

  Widget _buildRow(BuildContext context, Jiffy day, List<TaskEntity> tasks) {
    final theme = Theme.of(context);
    return Column(
      children: [
        TaskDragTarget(
          // 等任务流确认写入后，再从侧栏更新任务。
          operation: null,
          onWillAcceptWithDetails: (details) => details.data.parentId == null,
          onAccept: onTaskDropped,
          builder: (context, child, candidateData) => DecoratedBox(
            decoration: BoxDecoration(
              color: candidateData.isEmpty
                  ? null
                  : theme.colorScheme.primary.withValues(alpha: 0.14),
            ),
            child: child,
          ),
          child: Row(
            children: [
              SizedBox(
                width: TaskTimeBlockMetrics.timeLabelWidth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      context.l10n.allDay,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => TaskAllDayTaskStrip(
                    days: [day],
                    dayWidth: constraints.maxWidth,
                    maxHeight: maxHeight,
                    tasks: tasks,
                    wrapChips: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1),
      ],
    );
  }
}

/// 任务网格区：仅在 items / dayStart 变化时重建
class _TaskTimeBlockGridArea extends StatelessWidget {
  const _TaskTimeBlockGridArea({
    required this.gridKey,
    required this.gridWidth,
    required this.isDemo,
    required this.onDragMove,
    required this.onClearHover,
    required this.onTaskDropped,
  });

  final GlobalKey gridKey;
  final double gridWidth;
  final bool isDemo;
  final void Function(DragTargetDetails<TaskEntity> details) onDragMove;
  final VoidCallback onClearHover;
  final void Function(TaskEntity task, Offset offset) onTaskDropped;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      TaskTimeBlockBloc,
      TaskTimeBlockState,
      ({List<TaskTimeBlockLayoutItem> items, Jiffy dayStart})
    >(
      selector: (state) => (items: state.items, dayStart: state.dayStart),
      builder: (context, data) {
        return TaskDragTarget(
          key: gridKey,
          operation: isDemo ? null : TaskDragOperation.move,
          onMove: onDragMove,
          onLeave: (_) => onClearHover(),
          onAcceptWithDetails: (details) {
            onTaskDropped(details.data, details.offset);
          },
          child: Stack(
            children: [
              TaskTimeBlockAddArea(
                dayStart: data.dayStart,
                isDemo: isDemo,
                child: const TaskTimeBlockGrid(),
              ),
              for (final item in data.items)
                TaskTimeBlockItem(
                  key: ValueKey((item.task.id, item.task.occurrenceAt)),
                  item: item,
                  dayStart: data.dayStart,
                  parentWidth: gridWidth,
                  isDemo: isDemo,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TaskTimeBlockHoverOverlay extends StatelessWidget {
  const _TaskTimeBlockHoverOverlay();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      TaskTimeBlockBloc,
      TaskTimeBlockState,
      ({int? minutes, String? label})
    >(
      selector: (state) => (
        minutes: state.hoverMinutes,
        label: state.hoverLabel,
      ),
      builder: (context, data) {
        if (data.minutes == null || data.label == null) {
          return const SizedBox.shrink();
        }
        return TaskTimeBlockDragIndicator(
          minutes: data.minutes!,
          label: data.label!,
        );
      },
    );
  }
}
