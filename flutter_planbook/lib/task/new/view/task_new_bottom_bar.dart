import 'package:animate_do/animate_do.dart';
import 'package:app_settings/app_settings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/core/model/task_priority_x.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/task/duration/model/task_duration_entity.dart';
import 'package:flutter_planbook/task/new/cubit/task_new_cubit.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:planbook_core/planbook_core.dart';
import 'package:planbook_notification/planbook_notification.dart';
import 'package:planbook_repository/planbook_repository.dart';

class TaskNewBottomBar extends StatelessWidget {
  const TaskNewBottomBar({this.focusNode, super.key});

  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    return BlocSelector<TaskNewCubit, TaskNewState, bool>(
      selector: (state) => state.isInbox,
      builder: (context, isInbox) {
        return Row(
          children: [
            const SizedBox(width: 6),
            BlocSelector<TaskNewCubit, TaskNewState, TaskPriority>(
              selector: (state) => state.priority,
              builder: (context, priority) {
                final colorScheme = priority.getColorScheme(context);
                return CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size.square(kMinInteractiveDimension),
                  onPressed: () {
                    final cubit = context.read<TaskNewCubit>();
                    context.router.push(
                      TaskPriorityPickerRoute(
                        selectedPriority: cubit.state.priority,
                        onSelected: cubit.onPriorityChanged,
                      ),
                    );
                  },
                  child: FaIcon(
                    FontAwesomeIcons.solidFlag,
                    semanticLabel: l10n.priority,
                    color: colorScheme.primary,
                  ),
                );
              },
            ),
            BlocSelector<TaskNewCubit, TaskNewState, List<TagEntity>>(
              selector: (state) => state.tags,
              builder: (context, tags) {
                final brightness = Theme.of(context).brightness;
                final colorScheme = brightness == Brightness.dark
                    ? tags.firstOrNull?.dark
                    : tags.firstOrNull?.light;
                return CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size.square(kMinInteractiveDimension),
                  onPressed: () {
                    final cubit = context.read<TaskNewCubit>();
                    context.router.push(
                      TagPickerRoute(
                        selectedTags: cubit.state.tags,
                        onSelected: cubit.onTagsChanged,
                      ),
                    );
                  },
                  child: FaIcon(
                    FontAwesomeIcons.tags,
                    semanticLabel: l10n.tags,
                    color: colorScheme?.primary ?? Colors.grey.shade400,
                  ),
                );
              },
            ),
            BlocSelector<TaskNewCubit, TaskNewState, List<TaskEntity>>(
              selector: (state) => state.children,
              builder: (context, children) {
                return Badge.count(
                  isLabelVisible: children.isNotEmpty,
                  count: children.length,
                  backgroundColor: colorScheme.errorContainer,
                  offset: const Offset(-3, 3),
                  textColor: colorScheme.error,
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size.square(kMinInteractiveDimension),
                    onPressed: () async {
                      final cubit = context.read<TaskNewCubit>();
                      final children = await context.router
                          .push<List<TaskEntity>>(
                            TaskNewChildRoute(subTasks: cubit.state.children),
                          );
                      if (children is! List<TaskEntity> || !context.mounted) {
                        return;
                      }
                      context.read<TaskNewCubit>().onChildrenChanged(children);
                    },
                    child: RotatedBox(
                      quarterTurns: 1,
                      child: FaIcon(
                        FontAwesomeIcons.shareNodes,
                        semanticLabel: l10n.subtasks,
                        color: children.isNotEmpty
                            ? colorScheme.tertiary
                            : Colors.grey.shade400,
                      ),
                    ),
                  ),
                );
              },
            ),
            if (!isInbox) ...[
              BlocSelector<TaskNewCubit, TaskNewState, Jiffy?>(
                selector: (state) => state.endAt,
                builder: (context, endAt) {
                  return CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size.square(kMinInteractiveDimension),
                    child: FaIcon(
                      FontAwesomeIcons.solidClock,
                      semanticLabel: l10n.time,
                      color: endAt != null
                          ? colorScheme.tertiary
                          : Colors.grey.shade400,
                    ),
                    onPressed: () async {
                      final cubit = context.read<TaskNewCubit>();
                      print('onPressed: ${cubit.state.startAt}');
                      final entity = await context.router.push(
                        TaskDurationRoute(
                          startAt: cubit.state.startAt,
                          endAt: cubit.state.endAt,
                          isAllDay: cubit.state.isAllDay,
                        ),
                      );
                      if (entity is! TaskDurationEntity || !context.mounted) {
                        return;
                      }
                      cubit.onDurationChanged(entity);
                    },
                  );
                },
              ),
              BlocSelector<TaskNewCubit, TaskNewState, RecurrenceRule?>(
                selector: (state) => state.recurrenceRule,
                builder: (context, recurrenceRule) {
                  return CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size.square(kMinInteractiveDimension),
                    child: FaIcon(
                      FontAwesomeIcons.arrowsRotate,
                      semanticLabel: l10n.repeat,
                      color: recurrenceRule != null
                          ? colorScheme.tertiary
                          : Colors.grey.shade400,
                    ),
                    onPressed: () async {
                      final cubit = context.read<TaskNewCubit>();
                      final result = await context.router.push(
                        TaskRecurrenceRoute(
                          taskDate: cubit.state.date,
                          initialRecurrenceRule: cubit.state.recurrenceRule,
                        ),
                      );
                      if (!context.mounted) return;
                      if (result == false) {
                        cubit.onRecurrenceRuleChanged(null);
                      } else if (result is RecurrenceRule) {
                        cubit.onRecurrenceRuleChanged(result);
                      }
                    },
                  );
                },
              ),
              BlocSelector<TaskNewCubit, TaskNewState, List<EventAlarm>>(
                selector: (state) => state.alarms,
                builder: (context, alarms) {
                  return Badge.count(
                    isLabelVisible: alarms.isNotEmpty,
                    count: alarms.length,
                    backgroundColor: colorScheme.errorContainer,
                    offset: const Offset(-3, 3),
                    textColor: colorScheme.error,
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size.square(kMinInteractiveDimension),
                      child: FaIcon(
                        FontAwesomeIcons.solidBell,
                        semanticLabel: l10n.taskReminderChannelName,
                        color: alarms.isNotEmpty
                            ? colorScheme.tertiary
                            : Colors.grey.shade400,
                      ),
                      onPressed: () async {
                        final cubit = context.read<TaskNewCubit>();
                        if (cubit.state.startAt == null) {
                          return;
                        }
                        final granted = await AlarmNotificationService.instance
                            .requestPermissionIfNeeded();
                        if (!context.mounted) return;
                        if (granted == false) {
                          await _showNotificationPermissionDeniedDialog(
                            context,
                          );
                          return;
                        }
                        final alarms = await context.router.push(
                          TaskAlarmRoute(
                            initialAlarms: cubit.state.alarms,
                            taskStartAt: cubit.state.startAt!,
                            isAllDay: cubit.state.isAllDay,
                          ),
                        );
                        if (alarms is! List<EventAlarm> || !context.mounted) {
                          return;
                        }
                        cubit.onAlarmsChanged(alarms);
                      },
                    ),
                  );
                },
              ),
            ],
            const Spacer(),
            BlocBuilder<TaskNewCubit, TaskNewState>(
              builder: (context, state) {
                return CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  minimumSize: const Size.square(
                    kMinInteractiveDimension,
                  ),
                  onPressed:
                      state.title.trim().isEmpty ||
                          state.status == PageStatus.loading
                      ? null
                      : context.read<TaskNewCubit>().onSave,
                  child: FaIcon(
                    FontAwesomeIcons.solidPaperPlane,
                    semanticLabel: l10n.save,
                  ),
                ).shakeX(animate: state.status == PageStatus.failure);
              },
            ),
          ].animate(interval: 50.ms).fade(duration: 250.ms),
        );
      },
    );
  }

  Future<void> _showNotificationPermissionDeniedDialog(
    BuildContext context,
  ) async {
    final l10n = context.l10n;
    await showCupertinoDialog<void>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        content: Text(l10n.notificationPermissionDeniedHint),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.iKnow),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              Navigator.of(dialogContext).pop();
              AppSettings.openAppSettings(
                type: AppSettingsType.notification,
              );
            },
            child: Text(l10n.openSettings),
          ),
        ],
      ),
    );
  }
}
