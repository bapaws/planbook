import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/task/list/bloc/task_list_bloc.dart';
import 'package:flutter_planbook/task/service/task_action_service.dart';
import 'package:planbook_api/entity/task_entity.dart';

class TaskTimeBlockCompletionButton extends StatelessWidget {
  const TaskTimeBlockCompletionButton({
    required this.task,
    required this.isCompleted,
    required this.color,
    this.onToggle,
    super.key,
  });

  static const hitSize = 26.0;

  final TaskEntity task;
  final bool isCompleted;
  final Color color;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(hitSize),
      onPressed: () {
        if (task.children.isNotEmpty) {
          context.router.push(TaskDoneRoute(task: task));
          return;
        }
        onToggle?.call();
        context.read<TaskListBloc>().add(TaskListCompleted(task: task));
        unawaited(context.read<TaskActionService>().playCompletedFeedback());
      },
      child: Icon(
        isCompleted
            ? CupertinoIcons.checkmark_circle_fill
            : CupertinoIcons.circle,
        size: 15,
        color: color,
        semanticLabel: isCompleted
            ? context.l10n.uncompleteTask
            : context.l10n.completeTask,
      ),
    );
  }
}
