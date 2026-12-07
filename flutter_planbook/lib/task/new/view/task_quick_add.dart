import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/app/purchases/bloc/app_purchases_bloc.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/root/home/bloc/root_home_bloc.dart';
import 'package:flutter_planbook/root/task/bloc/root_task_bloc.dart';
import 'package:planbook_repository/planbook_repository.dart';

Future<void> openTaskQuickAdd(
  BuildContext context, {
  Jiffy? dueAt,
  TaskPriority? priority,
  List<TagEntity>? tags,
  bool? isAllDay,
}) async {
  final selectedTagIds =
      context.read<RootTaskBloc?>()?.state.selectedTagIds ?? const <String>{};
  final initialTags =
      tags ??
      [
        for (final tag
            in context.read<RootHomeBloc?>()?.state.tags ?? const <TagEntity>[])
          if (selectedTagIds.contains(tag.id)) tag,
      ];
  final purchases = context.read<AppPurchasesBloc?>();
  final isLimitReached =
      purchases != null &&
      !purchases.state.isPremium &&
      await purchases.isTaskLimitReached();
  if (!context.mounted) return;
  if (isLimitReached) {
    await context.router.push(const AppPurchasesRoute());
    return;
  }
  await context.router.push(
    TaskNewRoute(
      dueAt: dueAt,
      priority: priority,
      initialTags: initialTags,
      isAllDay: isAllDay ?? (dueAt != null ? true : null),
    ),
  );
}

class TaskQuickAddButton extends StatelessWidget {
  const TaskQuickAddButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: context.l10n.add,
      onPressed: onPressed,
      icon: const Icon(Icons.add, size: 20),
    );
  }
}

class TaskQuickAddArea extends StatelessWidget {
  const TaskQuickAddArea({
    required this.onTap,
    this.child = const SizedBox.expand(),
    super.key,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.add,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }
}
