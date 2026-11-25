import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/purchases/bloc/app_purchases_bloc.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/task/list/bloc/task_list_bloc.dart';
import 'package:flutter_planbook/task/list/view/task_list_bloc_provider.dart';
import 'package:flutter_planbook/task/time_block/bloc/task_time_block_bloc.dart';
import 'package:flutter_planbook/task/time_block/model/task_time_block_demo_data.dart';
import 'package:flutter_planbook/task/time_block/view/task_time_block_view.dart';
import 'package:jiffy/jiffy.dart';
import 'package:planbook_api/entity/task_entity.dart';

class TaskTimeBlockPage extends StatelessWidget {
  const TaskTimeBlockPage({
    required this.date,
    super.key,
  });

  final Jiffy date;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<AppPurchasesBloc, AppPurchasesState, bool>(
      selector: (state) => state.canUseTimeBlock,
      builder: (context, isPremium) => TaskTimeBlockDayScope(
        key: ValueKey(date.startOf(Unit.day)),
        date: date,
        isDemo: !isPremium,
        child: TaskTimeBlockView(isDemo: !isPremium),
      ),
    );
  }
}

/// 日时间块和周时间块使用相同的任务订阅与布局状态。
class TaskTimeBlockDayScope extends StatelessWidget {
  const TaskTimeBlockDayScope({
    required this.date,
    required this.isDemo,
    required this.child,
    this.startClock = true,
    this.useWeekDemo = false,
    super.key,
  });

  final Jiffy date;
  final bool isDemo;
  final bool startClock;
  final bool useWeekDemo;
  final Widget child;

  TaskTimeBlockBloc _createBloc(List<TaskEntity> tasks) {
    final bloc = TaskTimeBlockBloc(date: date, isDemo: isDemo)
      ..add(TaskTimeBlockTasksUpdated(tasks));
    if (startClock) bloc.add(const TaskTimeBlockStarted());
    return bloc;
  }

  @override
  Widget build(BuildContext context) {
    if (isDemo) {
      final demoTasks = buildTaskTimeBlockDemoTasks(
        date,
        context.l10n,
        forWeek: useWeekDemo,
      );
      return BlocProvider(
        create: (_) => _createBloc(demoTasks),
        child: child,
      );
    }

    return TaskListBlocProvider(
      requestEvent: () => TaskListDayAllRequested(date: date),
      child: BlocProvider(
        create: (context) =>
            _createBloc(context.read<TaskListBloc>().state.tasks),
        child: BlocListener<TaskListBloc, TaskListState>(
          listenWhen: (previous, current) => previous.tasks != current.tasks,
          listener: (context, state) {
            context.read<TaskTimeBlockBloc>().add(
              TaskTimeBlockTasksUpdated(state.tasks),
            );
          },
          child: child,
        ),
      ),
    );
  }
}
