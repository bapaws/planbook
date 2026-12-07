import 'package:app_hub_duo/app_hub_duo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/app/purchases/bloc/app_purchases_bloc.dart';
import 'package:flutter_planbook/root/task/bloc/root_task_bloc.dart';
import 'package:flutter_planbook/task/list/bloc/task_list_bloc.dart';
import 'package:flutter_planbook/task/list/view/task_list_bloc_provider.dart';
import 'package:flutter_planbook/task/source/bloc/task_source_bloc.dart';
import 'package:flutter_planbook/task/source/view/task_source_panel.dart';
import 'package:flutter_planbook/task/week/bloc/task_week_bloc.dart';
import 'package:flutter_planbook/task/week/model/task_week_day_color.dart';
import 'package:flutter_planbook/task/week/model/task_week_view_mode.dart';
import 'package:flutter_planbook/task/week/view/task_week_calendar_view.dart';
import 'package:flutter_planbook/task/week/view/task_week_cell.dart';
import 'package:flutter_planbook/task/week/view/task_week_first_cell.dart';
import 'package:flutter_planbook/task/week/view/task_week_list_view.dart';
import 'package:flutter_planbook/task/week/view/task_week_time_block_view.dart';
import 'package:planbook_core/planbook_core.dart';
import 'package:planbook_repository/planbook_repository.dart';

@RoutePage()
class TaskWeekPage extends StatelessWidget {
  const TaskWeekPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          TaskSourcePanelBloc(
            tasksRepository: context.read(),
            tagsRepository: context.read(),
            taskActionService: context.read(),
          )..add(
            TaskSourcePanelLoaded(
              isCompleted: context.read<RootTaskBloc>().isCompleted,
              selectedTagIds: context.read<RootTaskBloc>().state.selectedTagIds,
            ),
          ),
      child: BlocListener<RootTaskBloc, RootTaskState>(
        listenWhen: (previous, current) =>
            previous.showCompleted != current.showCompleted ||
            previous.selectedTagIds != current.selectedTagIds,
        listener: (context, state) {
          context.read<TaskSourcePanelBloc>().add(
            TaskSourcePanelFilterChanged(
              isCompleted: state.isCompleted,
              selectedTagIds: state.selectedTagIds,
            ),
          );
        },
        child: BlocBuilder<TaskWeekBloc, TaskWeekState>(
          // 笔记和日历展开由各自区域监听，避免重建整周任务网格。
          buildWhen: (previous, current) => previous.date != current.date,
          builder: (context, state) {
            return BlocSelector<RootTaskBloc, RootTaskState, TaskWeekViewMode>(
              selector: (rootState) => rootState.weekViewMode,
              builder: (context, viewMode) {
                return _TaskWeekPage(
                  weekDays: state.weekDays,
                  viewMode: viewMode,
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _TaskWeekPage extends StatelessWidget {
  const _TaskWeekPage({
    required this.weekDays,
    required this.viewMode,
  });

  final List<Jiffy> weekDays;
  final TaskWeekViewMode viewMode;

  static const spacing = 8.0;

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    return AnimatedSwitcher(
      duration: Durations.medium1,
      child: switch (viewMode) {
        TaskWeekViewMode.grid =>
          isLandscape
              ? _buildLandscapeLayout(context)
              : _buildPortraitLayout(context),
        TaskWeekViewMode.list || TaskWeekViewMode.timeBlock => KeyedSubtree(
          key: ValueKey(viewMode),
          child: _buildLayoutWithSourcePanel(),
        ),
      },
    );
  }

  Widget _buildLayoutWithSourcePanel() {
    return BlocSelector<AppPurchasesBloc, AppPurchasesState, bool>(
      selector: (state) => viewMode == TaskWeekViewMode.timeBlock
          ? state.canUseTimeBlock
          : state.isPremium,
      builder: (context, canUseView) {
        return BlocSelector<RootTaskBloc, RootTaskState, bool>(
          selector: (state) => state.showSourcePanel,
          builder: (context, showSourcePanel) {
            // 演示模式也展示侧栏，投放操作由 isDemo 引导付费
            final trailing = showSourcePanel
                ? const TaskSourcePanel(
                    key: ValueKey('week_source_panel'),
                  )
                : null;
            if (viewMode == TaskWeekViewMode.timeBlock) {
              return Column(
                children: [
                  _buildCalendarView(context),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: TaskWeekTimeBlockView(
                            weekDays: weekDays,
                            isDemo: !canUseView,
                            hasSourcePanel: showSourcePanel,
                          ),
                        ),
                        if (trailing != null) trailing,
                      ],
                    ),
                  ),
                ],
              );
            }
            return TaskWeekListView(
              key: ValueKey(canUseView ? 'week_list_view' : 'week_list_demo'),
              weekDays: weekDays,
              trailing: trailing,
              isDemo: !canUseView,
            );
          },
        );
      },
    );
  }

  Widget _buildCalendarView(BuildContext context) {
    return BlocSelector<TaskWeekBloc, TaskWeekState, bool>(
      key: const ValueKey('calendar_view'),
      selector: (state) => state.isCalendarExpanded,
      builder: (context, isExpanded) => AnimatedSwitcher(
        duration: Durations.medium1,
        transitionBuilder: (child, animation) =>
            SizeTransition(sizeFactor: animation, child: child),
        child: isExpanded
            ? TaskWeekCalendarView(
                date: weekDays[0],
                onDateSelected: (date) {
                  context.read<TaskWeekBloc>().add(
                    TaskWeekDateSelected(date: date),
                  );
                },
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  /// 横屏布局: 2行4列
  Widget _buildLandscapeLayout(BuildContext context) {
    return Column(
      children: [
        _buildCalendarView(context),
        Expanded(
          child: Row(
            children: [
              _buildFirstCell(),
              _buildDayCell(context, 0),
              _buildDayCell(context, 1),
              _buildDayCell(context, 2),
            ],
          ),
        ),
        const SizedBox(height: spacing),
        Expanded(
          child: Row(
            children: [
              _buildDayCell(context, 3),
              _buildDayCell(context, 4),
              _buildDayCell(context, 5),
              _buildDayCell(context, 6),
            ],
          ),
        ),
        SizedBox(
          height:
              duoBottomBarReserve(context) +
              MediaQuery.of(context).padding.bottom,
        ),
      ],
    );
  }

  /// 竖屏布局: 4行2列
  Widget _buildPortraitLayout(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        _buildCalendarView(context),
        Divider(
          height: 1,
          color: theme.colorScheme.surfaceContainer,
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildFirstCell(),
              VerticalDivider(
                width: 1,
                color: theme.colorScheme.surfaceContainer,
                thickness: 1,
              ),
              _buildDayCell(context, 0),
            ],
          ),
        ),
        Divider(
          height: 1,
          color: theme.colorScheme.surfaceContainer,
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildDayCell(context, 1),
              VerticalDivider(
                width: 1,
                color: theme.colorScheme.surfaceContainer,
                thickness: 1,
              ),
              _buildDayCell(context, 2),
            ],
          ),
        ),
        Divider(
          height: 1,
          color: theme.colorScheme.surfaceContainer,
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildDayCell(context, 3),
              VerticalDivider(
                width: 1,
                color: theme.colorScheme.surfaceContainer,
                thickness: 1,
              ),
              _buildDayCell(context, 4),
            ],
          ),
        ),
        Divider(
          height: 1,
          color: theme.colorScheme.surfaceContainer,
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildDayCell(context, 5),
              VerticalDivider(
                width: 1,
                color: theme.colorScheme.surfaceContainer,
                thickness: 1,
              ),
              _buildDayCell(context, 6),
            ],
          ),
        ),
        Divider(
          height: 1,
          color: theme.colorScheme.surfaceContainer,
        ),
        SizedBox(
          height:
              duoBottomBarReserve(context) +
              MediaQuery.of(context).padding.bottom,
        ),
      ],
    );
  }

  Widget _buildFirstCell() {
    return const TaskWeekFirstCell();
  }

  Widget _buildDayCell(BuildContext context, int index) {
    final day = weekDays[index];
    return TaskListBlocProvider(
      key: ValueKey(day.dateKey),
      requestEvent: () => TaskListDayAllRequested(
        date: day,
        isCompleted: context.read<RootTaskBloc>().isCompleted,
        selectedTagIds: context.read<RootTaskBloc>().state.selectedTagIds,
      ),
      child: TaskWeekCell(
        title: day.E,
        subtitle: day.date.toString(),
        day: day,
        colorScheme: context.colorSchemeForWeekDay(day),
      ),
    );
  }
}
