import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/app/bloc/app_bloc.dart';
import 'package:flutter_planbook/app/view/app_icon.dart';
import 'package:flutter_planbook/core/model/quadrant_config_x.dart';
import 'package:flutter_planbook/core/model/task_priority_x.dart';
import 'package:flutter_planbook/core/view/app_scaffold.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:planbook_api/database/task_priority.dart';
import 'package:planbook_core/view/navigation_bar_back_button.dart';

@RoutePage()
class TaskPriorityPickerPage extends StatelessWidget {
  const TaskPriorityPickerPage({
    required this.selectedPriority,
    this.onSelected,
    super.key,
  });

  final TaskPriority selectedPriority;
  final ValueChanged<TaskPriority>? onSelected;

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      borderRadius: BorderRadius.circular(16),
      constraints: BoxConstraints(
        maxHeight:
            kToolbarHeight +
            kToolbarHeight * TaskPriority.values.length +
            MediaQuery.of(context).padding.bottom +
            24,
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(
        children: [
          AppBar(
            forceMaterialTransparency: true,
            leading: const NavigationBarCloseButton(),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                children: [
                  for (final priority in TaskPriority.values.reversed)
                    _buildPriorityItem(context, priority),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriorityItem(BuildContext context, TaskPriority priority) {
    final colorScheme = priority.getColorScheme(context);
    final configs = context.select((AppBloc b) => b.state.quadrantConfigs);
    return CupertinoButton(
      child: Row(
        children: [
          AppIcon(
            FontAwesomeIcons.solidFlag.data,
            backgroundColor: colorScheme.primaryContainer,
            foregroundColor: colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              configs.nameOf(priority, context.l10n),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colorScheme.primary,
              ),
            ),
          ),
          if (priority == selectedPriority)
            FaIcon(
              FontAwesomeIcons.check,
              color: colorScheme.onSurface,
              size: 16,
            ),
        ],
      ),
      onPressed: () {
        onSelected?.call(priority);
        context.router.maybePop(priority);
      },
    );
  }
}
