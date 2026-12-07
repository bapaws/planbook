import 'package:app_hub_duo/app_hub_duo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/core/view/app_empty_task_view.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/root/home/bloc/root_home_bloc.dart';
import 'package:flutter_planbook/root/task/bloc/root_task_bloc.dart';
import 'package:flutter_planbook/task/inbox/bloc/task_inbox_bloc.dart';
import 'package:flutter_planbook/task/list/bloc/task_list_bloc.dart';
import 'package:flutter_planbook/task/list/view/task_list_bloc_provider.dart';
import 'package:flutter_planbook/task/list/view/task_list_header.dart';
import 'package:flutter_planbook/task/list/view/task_list_view.dart';
import 'package:flutter_planbook/task/new/view/task_quick_add.dart';
import 'package:flutter_planbook/task/priority/view/task_priority_page.dart';
import 'package:planbook_repository/planbook_repository.dart';

@RoutePage()
class TaskInboxPage extends StatelessWidget {
  const TaskInboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          TaskInboxBloc(
            tasksRepository: context.read(),
          )..add(
            TaskInboxRequested(
              isCompleted: context.read<RootTaskBloc>().isCompleted,
            ),
          ),
      child: BlocListener<RootTaskBloc, RootTaskState>(
        listenWhen: (previous, current) =>
            previous.showCompleted != current.showCompleted,
        listener: (context, state) {
          context.read<TaskInboxBloc>().add(
            TaskInboxRequested(isCompleted: state.isCompleted),
          );
        },
        child: const _TaskInboxPage(),
      ),
    );
  }
}

class _TaskInboxPage extends StatelessWidget {
  const _TaskInboxPage();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<TaskInboxBloc, TaskInboxState, bool>(
      selector: (state) => state.count == 0,
      builder: (context, isEmpty) => BlocBuilder<RootTaskBloc, RootTaskState>(
        buildWhen: (previous, current) =>
            previous.dayViewType != current.dayViewType ||
            previous.priorityStyle != current.priorityStyle ||
            previous.hasTagFilter != current.hasTagFilter,
        builder: (context, state) => AnimatedSwitcher(
          duration: Durations.medium1,
          child: switch (state.dayViewType) {
            RootTaskViewType.priority => TaskPriorityPage(
              style: state.priorityStyle,
              mode: TaskListMode.inbox,
            ),
            RootTaskViewType.list || RootTaskViewType.timeBlock =>
              isEmpty && !state.hasTagFilter
                  ? TaskQuickAddArea(
                      onTap: () => openTaskQuickAdd(context),
                      child: AppEmptyTaskView(
                        title: context.l10n.taskEmptyInbox,
                      ),
                    )
                  : const _TaskInboxListPage(),
          },
        ),
      ),
    );
  }
}

class _TaskInboxListPage extends StatelessWidget {
  const _TaskInboxListPage();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<RootTaskBloc, RootTaskState, Set<String>>(
      selector: (state) => state.selectedTagIds,
      builder: (context, selectedTagIds) {
        return BlocSelector<RootHomeBloc, RootHomeState, List<TagEntity>>(
          selector: (state) => state.tags,
          builder: (context, tags) {
            final filteredTags = tags.where(
              (tag) => selectedTagIds.isEmpty
                  ? tag.parentId == null
                  : selectedTagIds.contains(tag.id),
            );
            return CustomScrollView(
              slivers: [
                if (selectedTagIds.isEmpty) _buildTaskList(context),
                for (final tag in filteredTags)
                  _buildTaskList(
                    context,
                    tag: tag,
                    showEmptyHeader: selectedTagIds.isNotEmpty,
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height:
                        16 +
                        duoBottomBarReserve(context) +
                        MediaQuery.of(context).padding.bottom,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildTaskList(
    BuildContext context, {
    TagEntity? tag,
    bool showEmptyHeader = false,
  }) {
    return TaskListBlocProvider(
      key: tag != null ? ValueKey(tag.id) : const ValueKey('no-tag'),
      mode: TaskListMode.inbox,
      requestEvent: () => TaskListRequested(tagId: tag?.id),
      child: BlocBuilder<TaskListBloc, TaskListState>(
        builder: (context, state) => TaskListView(
          tasks: state.tasks,
          showEmptyHeader: showEmptyHeader,
          header: tag == null
              ? null
              : TaskListHeader(
                  tag: tag,
                  trailing: TaskQuickAddButton(
                    onPressed: () => openTaskQuickAdd(context, tags: [tag]),
                  ),
                ),
        ),
      ),
    );
  }
}
