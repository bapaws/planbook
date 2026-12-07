import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/core/view/app_scaffold.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/tag/list/bloc/tag_list_bloc.dart';
import 'package:flutter_planbook/task/new/cubit/task_new_cubit.dart';
import 'package:flutter_planbook/task/new/view/task_new_bottom_bar.dart';
import 'package:flutter_planbook/task/new/view/task_new_date_view.dart';
import 'package:planbook_core/planbook_core.dart';
import 'package:planbook_repository/planbook_repository.dart';

@RoutePage()
class TaskNewPage extends StatelessWidget {
  const TaskNewPage({
    this.initialTask,
    this.dueAt,
    this.priority,
    this.initialTags = const [],
    this.isAllDay,
    super.key,
  });

  final TaskEntity? initialTask;

  /// 非全天任务使用此值的时刻作为开始时间。
  final Jiffy? dueAt;
  final TaskPriority? priority;
  final List<TagEntity> initialTags;
  final bool? isAllDay;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => TaskNewCubit(
            tasksRepository: context.read(),
            taskActionService: context.read(),
            initialTask: initialTask,
            dueAt: dueAt,
            priority: priority,
            initialTags: initialTags,
            isAllDay: isAllDay,
          ),
        ),
        BlocProvider(
          create: (context) => TagListBloc(
            tagsRepository: context.read(),
            mode: TagListMode.multiSelect,
          )..add(const TagListRequested()),
        ),
      ],
      child: MultiBlocListener(
        listeners: [
          BlocListener<TagListBloc, TagListState>(
            listenWhen: (previous, current) =>
                previous.selectedTagIds != current.selectedTagIds,
            listener: (context, state) {
              final selectedTagIds = state.selectedTagIds;
              final selectedTags = state.tags
                  .where((tag) => selectedTagIds.contains(tag.id))
                  .toList();
              context.read<TaskNewCubit>().onTagsChanged(selectedTags);
            },
          ),
          BlocListener<TaskNewCubit, TaskNewState>(
            listenWhen: (previous, current) =>
                previous.status == PageStatus.loading &&
                current.status == PageStatus.success &&
                previous.tags != current.tags &&
                current.tags.isNotEmpty,
            listener: (context, state) {
              // 当草稿恢复后，同步 tags 到 TagListBloc
              final tagListBloc = context.read<TagListBloc>();
              final currentSelectedTags = tagListBloc.state.selectedTagIds;
              final selectedTags = tagListBloc.state.tags
                  .where((tag) => currentSelectedTags.contains(tag.id))
                  .toList();
              context.read<TaskNewCubit>().onTagsChanged(selectedTags);
            },
          ),
          BlocListener<TaskNewCubit, TaskNewState>(
            listenWhen: (previous, current) =>
                previous.status != current.status &&
                current.status == PageStatus.success,
            listener: (context, state) {
              if (state.status == PageStatus.loading) {
                EasyLoading.show(maskType: EasyLoadingMaskType.clear);
              } else if (EasyLoading.isShow) {
                EasyLoading.dismiss();
              }
              if (state.status == PageStatus.success) {
                context.router.maybePop();
              }
            },
          ),
          BlocListener<TaskNewCubit, TaskNewState>(
            listenWhen: (previous, current) =>
                previous.showEditModeSelection !=
                    current.showEditModeSelection &&
                current.showEditModeSelection,
            listener: (context, state) async {
              final editMode = await showCupertinoDialog<RecurringTaskEditMode>(
                context: context,
                builder: (context) => CupertinoAlertDialog(
                  title: Text(context.l10n.editModeSelection),
                  actions: [
                    CupertinoDialogAction(
                      onPressed: () {
                        Navigator.pop(
                          context,
                          RecurringTaskEditMode.allEvents,
                        );
                      },
                      child: Text(context.l10n.allEvents),
                    ),
                    CupertinoDialogAction(
                      onPressed: () {
                        Navigator.pop(
                          context,
                          RecurringTaskEditMode.thisAndFutureEvents,
                        );
                      },
                      child: Text(context.l10n.thisAndFutureEvents),
                    ),
                    CupertinoDialogAction(
                      onPressed: () {
                        Navigator.pop(
                          context,
                          RecurringTaskEditMode.thisEventOnly,
                        );
                      },
                      child: Text(context.l10n.thisEventOnly),
                    ),
                    CupertinoDialogAction(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      child: Text(context.l10n.cancel),
                    ),
                  ],
                ),
              );
              if (context.mounted && editMode != null) {
                await context.read<TaskNewCubit>().onEditModeSelected(
                  editMode,
                );
              }
            },
          ),
        ],
        child: const _TaskNewPage(),
      ),
    );
  }
}

class _TaskNewPage extends StatefulWidget {
  const _TaskNewPage();

  @override
  State<_TaskNewPage> createState() => _TaskNewPageState();
}

class _TaskNewPageState extends State<_TaskNewPage> {
  final _titleController = TextEditingController();
  final _titleFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final cubit = context.read<TaskNewCubit>();
      final state = cubit.state;
      _titleController.text = state.initialTask?.title ?? state.title;
      _titleFocusNode.requestFocus();
      cubit.onFocusChanged(TaskNewFocus.title);

      if (state.tags.isNotEmpty) {
        context.read<TagListBloc>().add(TagListMultiSelected(tags: state.tags));
      }
    });

    _titleFocusNode.addListener(() {
      if (_titleFocusNode.hasFocus) {
        context.read<TaskNewCubit>().onFocusChanged(TaskNewFocus.title);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final query = MediaQuery.of(context);
    final maxHeight = query.size.height - query.padding.top;
    return AppPageScaffold(
      constraints: BoxConstraints(
        maxHeight: maxHeight,
      ),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.hardEdge,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BlocSelector<TaskNewCubit, TaskNewState, Jiffy?>(
            selector: (state) => state.date,
            builder: (context, date) {
              return TaskNewDateView(
                date: date,
                onDateChanged: (date) {
                  _onDateChanged(context, date);
                },
              );
            },
          ),
          const SizedBox(height: 12),
          Flexible(
            child: TextField(
              controller: _titleController,
              focusNode: _titleFocusNode,
              decoration: InputDecoration(
                hintText: l10n.taskTitleHint,
                hintStyle: textTheme.bodyLarge?.copyWith(
                  color: Colors.grey[400],
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                ),
                isDense: true,
              ),
              minLines: 3,
              maxLines: 20,
              style: textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurface,
              ),
              onChanged: (value) {
                context.read<TaskNewCubit>().onTitleChanged(value);
              },
            ),
          ),
          const SizedBox(height: 12),
          TaskNewBottomBar(focusNode: _titleFocusNode),
          SizedBox(
            height: query.padding.bottom + query.viewInsets.bottom,
          ),
          // BlocSelector<TaskNewCubit, TaskNewState, TaskNewFocus>(
          //   selector: (state) => state.focus,
          //   builder: (context, focus) {
          //     return AnimatedSwitcher(
          //       duration: Durations.medium1,
          //       switchInCurve: Curves.easeInOut,
          //       switchOutCurve: Curves.easeInOut,
          //       transitionBuilder: (child, animation) => SizeTransition(
          //         sizeFactor: animation,
          //         child: FadeTransition(
          //           opacity: animation,
          //           child: child,
          //         ),
          //       ),
          //       child: _buildBottomView(focus),
          //     );
          //   },
          // ),
        ],
      ),
    );
  }

  void _onDateChanged(BuildContext context, Jiffy? date) {
    context.read<TaskNewCubit>().onDueAtChanged(date);

    context.read<TaskNewCubit>().onFocusChanged(
      TaskNewFocus.title,
    );
    FocusScope.of(context).requestFocus();
  }
}
