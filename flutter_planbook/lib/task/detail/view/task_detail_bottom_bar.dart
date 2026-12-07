import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/core/view/app_scaffold.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/root/home/view/root_home_bottom_bar.dart';
import 'package:flutter_planbook/task/detail/bloc/task_detail_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class TaskDetailBottomBar extends StatelessWidget {
  const TaskDetailBottomBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const _TaskDetailCompleteButton(),
        if (!DuoPageLayout.hasSideActionOf(context)) ...[
          const Spacer(),
          const TaskDetailNoteButton(),
        ],
      ],
    );
  }
}

class _TaskDetailCompleteButton extends StatelessWidget {
  const _TaskDetailCompleteButton();

  @override
  Widget build(BuildContext context) {
    final task = context.select((TaskDetailBloc bloc) => bloc.state.task);
    if (task == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final label = task.isCompleted ? l10n.uncompleteTask : l10n.completeTask;
    final remaining = task.children.where((child) => !child.isCompleted).length;
    final countLabel = !task.isCompleted && task.children.isNotEmpty
        ? l10n.incompleteSubtasksCount(remaining)
        : null;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      onPressed: () async {
        final bloc = context.read<TaskDetailBloc>();
        await context.router.push(TaskDoneRoute(task: task));
        if (context.mounted) bloc.add(const TaskDetailRequested());
      },
      child: Container(
        width: kRootBottomBarItemHeight * 2,
        constraints: const BoxConstraints(minHeight: kRootBottomBarItemHeight),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(kRootBottomBarItemHeight),
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.surfaceContainerHighest,
              blurRadius: 12,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: AnimatedSwitcher(
            duration: Durations.short4,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                if (countLabel != null)
                  Text(
                    countLabel,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TaskDetailNoteButton extends StatelessWidget {
  const TaskDetailNoteButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final task = context.select((TaskDetailBloc bloc) => bloc.state.task);
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      onPressed: task == null
          ? null
          : () => context.router.push(NoteNewRoute(initialTask: task)),
      child: Container(
        width: kRootBottomBarItemHeight,
        height: kRootBottomBarItemHeight,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: colorScheme.surfaceContainerHighest,
              blurRadius: 12,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: FaIcon(
          FontAwesomeIcons.featherPointed,
          size: 18,
          color: colorScheme.onSurface,
          semanticLabel: context.l10n.newNote,
        ),
      ),
    );
  }
}
