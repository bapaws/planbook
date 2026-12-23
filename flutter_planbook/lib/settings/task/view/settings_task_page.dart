import 'package:collection/collection.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/app/bloc/app_bloc.dart';
import 'package:flutter_planbook/app/purchases/bloc/app_purchases_bloc.dart';
import 'package:flutter_planbook/app/view/app_icon.dart';
import 'package:flutter_planbook/core/model/quadrant_config_x.dart';
import 'package:flutter_planbook/core/model/task_priority_x.dart';
import 'package:flutter_planbook/core/view/app_scaffold.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/settings/home/view/settings_row.dart';
import 'package:flutter_planbook/settings/home/view/settings_section_header.dart';
import 'package:flutter_planbook/settings/task/cubit/settings_task_cubit.dart';
import 'package:flutter_planbook/settings/task/model/task_priority_style.dart';
import 'package:flutter_planbook/settings/task/view/settings_task_note_rule_tile.dart';
import 'package:flutter_planbook/settings/task/view/settings_task_reminder_tile.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:planbook_api/planbook_api.dart';
import 'package:planbook_notification/planbook_notification.dart';
import 'package:pull_down_button/pull_down_button.dart';

@RoutePage()
class SettingsTaskPage extends StatelessWidget {
  const SettingsTaskPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SettingsTaskCubit(
        settingsRepository: context.read(),
      )..onRequested(),
      child: const _SettingsTaskPage(),
    );
  }
}

class _SettingsTaskPage extends StatelessWidget {
  const _SettingsTaskPage();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppScaffold(
      appBar: DuoPageBar(
        forceMaterialTransparency: true,
        title: Text(context.l10n.task),
        leading: const DuoPageBackButton(),
      ),
      body: ListView(
        children: [
          if (AlarmNotificationService.instance.requiresOptIn)
            const SettingsTaskReminderTile(),
          SettingsRow(
            onPressed: () {
              final isPlayingCompletedSound = context
                  .read<SettingsTaskCubit>()
                  .state
                  .isPlayingCompletedSound;
              context.read<SettingsTaskCubit>().onCompletedSoundChanged(
                isPlaying: !isPlayingCompletedSound,
              );
            },
            leading: const FaIcon(
              FontAwesomeIcons.solidBell,
              size: 20,
              color: Colors.blue,
            ),
            title: Text(context.l10n.completedSound),
            trailing: BlocSelector<SettingsTaskCubit, SettingsTaskState, bool>(
              selector: (state) => state.isPlayingCompletedSound,
              builder: (context, isPlayingCompletedSound) => CupertinoSwitch(
                value: isPlayingCompletedSound,
                onChanged: (value) {
                  context.read<SettingsTaskCubit>().onCompletedSoundChanged(
                    isPlaying: value,
                  );
                },
              ),
            ),
          ),
          PullDownButton(
            buttonAnchor: PullDownMenuAnchor.end,
            itemBuilder: (context) {
              final selectedStyle = context
                  .read<SettingsTaskCubit>()
                  .state
                  .priorityStyle;
              return [
                for (final style in TaskPriorityStyle.values)
                  PullDownMenuItem.selectable(
                    title: style.getTitle(context),
                    iconWidget: FaIcon(
                      style.getIcon(),
                      size: 20,
                    ),
                    selected: style == selectedStyle,
                    onTap: () {
                      if (!context.read<AppPurchasesBloc>().isPremium) {
                        context.router.push(const AppPurchasesRoute());
                        return;
                      }
                      context.read<SettingsTaskCubit>().onPriorityStyleChanged(
                        style,
                      );
                    },
                  ),
              ];
            },
            buttonBuilder: (context, showMenu) =>
                BlocSelector<
                  SettingsTaskCubit,
                  SettingsTaskState,
                  TaskPriorityStyle
                >(
                  selector: (state) => state.priorityStyle,
                  builder: (context, priorityStyle) => SettingsRow(
                    onPressed: showMenu,
                    leading: const FaIcon(
                      FontAwesomeIcons.solidFlag,
                      size: 20,
                      color: Colors.lime,
                    ),
                    title: Text(context.l10n.priorityHeaderStyle),
                    additionalInfo: Text(
                      priorityStyle.getTitle(context),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
          ),
          SettingsRow(
            onPressed: () {
              if (!context.read<AppPurchasesBloc>().isPremium) {
                context.router.push(const AppPurchasesRoute());
                return;
              }
              context.router.push(const SettingsQuadrantRoute());
            },
            leading: const FaIcon(
              FontAwesomeIcons.tableCellsLarge,
              size: 20,
              color: Colors.deepPurple,
            ),
            title: Text(context.l10n.quadrantCustomize),
          ),
          SettingsSectionHeader(
            title: context.l10n.noteRules,
          ),
          for (final priority in TaskPriority.values.reversed)
            _buildPriorityItem(context, priority),
          BlocSelector<SettingsTaskCubit, SettingsTaskState, TaskAutoNoteRule?>(
            selector: (state) => state.taskAutoNoteRules.firstWhereOrNull(
              (rule) => rule.isSubtask,
            ),
            builder: (context, taskAutoNoteRule) => SettingsTaskNoteRuleTile(
              leading: RotatedBox(
                quarterTurns: 1,
                child: AppIcon(
                  FontAwesomeIcons.shareNodes.data,
                  size: 20,
                  foregroundColor: theme.colorScheme.primary,
                  backgroundColor: theme.colorScheme.primaryContainer,
                ),
              ),
              title: Text(
                context.l10n.subtasks,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              type: taskAutoNoteRule?.type ?? TaskAutoNoteType.none,
              onChanged: (type) {
                context.read<SettingsTaskCubit>().onSubtaskRuleTypeChanged(
                  type,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriorityItem(BuildContext context, TaskPriority priority) {
    final colorScheme = priority.getColorScheme(context);
    final theme = Theme.of(context);
    final configs = context.select((AppBloc b) => b.state.quadrantConfigs);
    return BlocSelector<
      SettingsTaskCubit,
      SettingsTaskState,
      TaskAutoNoteRule?
    >(
      selector: (state) => state.taskAutoNoteRules.firstWhereOrNull(
        (rule) => rule.priority == priority,
      ),
      builder: (context, taskAutoNoteRule) {
        return SettingsTaskNoteRuleTile(
          leading: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              '${priority.value}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onPrimaryContainer,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            configs.nameOf(priority, context.l10n),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colorScheme.primary,
            ),
          ),
          type: taskAutoNoteRule?.type ?? TaskAutoNoteType.none,
          onChanged: (type) {
            context.read<SettingsTaskCubit>().onPriorityRuleTypeChanged(
              priority,
              type,
            );
          },
        );
      },
    );
  }
}
