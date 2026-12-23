import 'package:app_settings/app_settings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:planbook_notification/planbook_notification.dart';

Future<bool> setTaskRemindersEnabled(
  BuildContext context, {
  required bool enabled,
}) async {
  final reminders = AlarmNotificationService.instance;
  try {
    if (enabled) {
      final alreadyEnabled = await reminders.areRemindersEnabled();
      if (!context.mounted) return false;
      if (!alreadyEnabled && !await _confirmTaskReminderWakeup(context)) {
        return false;
      }
      if (!context.mounted) return false;
      final granted = await reminders.requestPermissionIfNeeded();
      if (!context.mounted) return false;
      if (granted == false || (reminders.requiresOptIn && granted != true)) {
        await _showNotificationPermissionDenied(context);
        return false;
      }
      if (alreadyEnabled) return true;
    }
    if (await reminders.setRemindersEnabled(enabled: enabled)) return true;
  } on Exception catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.saveFailed)),
    );
  }
  return false;
}

Future<bool> _confirmTaskReminderWakeup(BuildContext context) async {
  final l10n = context.l10n;
  return await showCupertinoDialog<bool>(
        context: context,
        builder: (dialogContext) => CupertinoAlertDialog(
          title: Text(l10n.taskReminderChannelName),
          content: Text(l10n.taskReminderWakeupNotice),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            CupertinoDialogAction(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.enableTaskReminders),
            ),
          ],
        ),
      ) ??
      false;
}

Future<void> _showNotificationPermissionDenied(BuildContext context) {
  final l10n = context.l10n;
  return showCupertinoDialog<void>(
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
            AppSettings.openAppSettings(type: AppSettingsType.notification);
          },
          child: Text(l10n.openSettings),
        ),
      ],
    ),
  );
}
