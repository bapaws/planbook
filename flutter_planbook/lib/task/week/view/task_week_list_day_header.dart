import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/root/task/bloc/root_task_bloc.dart';
import 'package:flutter_planbook/root/task/model/root_task_tab.dart';
import 'package:flutter_planbook/task/list/view/task_drag_target.dart';
import 'package:flutter_planbook/task/list/view/task_drag_to_day.dart';
import 'package:flutter_planbook/task/today/bloc/task_today_bloc.dart';
import 'package:flutter_planbook/task/week/view/task_week_day_badge.dart';
import 'package:jiffy/jiffy.dart';

/// 列表视图每天的左侧日期列；可接收拖拽任务并改到当天。
class TaskWeekListDayHeader extends StatelessWidget {
  const TaskWeekListDayHeader({
    required this.day,
    required this.colorScheme,
    this.isDemo = false,
    super.key,
  });

  final Jiffy day;
  final ColorScheme colorScheme;

  /// 是否为演示模式（非会员）
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    return TaskDragTarget(
      onWillAcceptWithDetails: (details) =>
          TaskDropArea.wouldMoveToDay(details.data, day),
      onAccept: (task) {
        // 演示模式下任何投放操作都进入付费墙
        if (isDemo) {
          context.router.push(const AppPurchasesRoute());
          return;
        }
        TaskDropArea.moveTaskToDay(context, task, day);
      },
      builder: (context, child, candidateData) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _navigateToDay(context),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: child,
            ),
          ),
        );
      },
      child: TaskWeekDayBadge(
        day: day,
        colorScheme: colorScheme,
        isToday: day.isSame(Jiffy.now(), unit: Unit.day),
      ),
    );
  }

  void _navigateToDay(BuildContext context) {
    context.tabsRouter.setActiveIndex(RootTaskTab.day.index);
    final isCompleted = context.read<RootTaskBloc>().isCompleted;
    context.read<TaskTodayBloc>().add(
      TaskTodayDateSelected(date: day, isCompleted: isCompleted),
    );
  }
}
