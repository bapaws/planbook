import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/settings/home/view/settings_row.dart';
import 'package:flutter_planbook/task/alarm/view/task_reminder_settings.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:planbook_notification/planbook_notification.dart';

class SettingsTaskReminderTile extends StatefulWidget {
  const SettingsTaskReminderTile({super.key});

  @override
  State<SettingsTaskReminderTile> createState() =>
      _SettingsTaskReminderTileState();
}

class _SettingsTaskReminderTileState extends State<SettingsTaskReminderTile> {
  final AlarmNotificationService _reminders = AlarmNotificationService.instance;
  late Future<bool> _enabled = _reminders.areRemindersEnabled();

  Future<bool> _change(bool enabled) async {
    await setTaskRemindersEnabled(context, enabled: enabled);
    return _reminders.areRemindersEnabled();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FutureBuilder<bool>(
          future: _enabled,
          builder: (context, snapshot) => SettingsRow(
            leading: const FaIcon(
              FontAwesomeIcons.solidClock,
              size: 20,
              color: Colors.teal,
            ),
            title: Text(l10n.taskReminderChannelName),
            trailing: CupertinoSwitch(
              value: snapshot.data ?? false,
              onChanged: snapshot.connectionState == ConnectionState.done
                  ? (enabled) => setState(() {
                      _enabled = _change(enabled);
                    })
                  : null,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            l10n.taskReminderWakeupNotice,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
