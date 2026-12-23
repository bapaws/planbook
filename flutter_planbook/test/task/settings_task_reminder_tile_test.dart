import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
// Widget 测试需要手动注册由提醒包引入的 Android 通知插件。
// ignore: depend_on_referenced_packages
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/settings/task/view/settings_task_reminder_tile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planbook_notification/planbook_notification.dart';

void main() {
  const alarmChannel = MethodChannel('planbook/task_alarm');
  const notificationChannel = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  var enabled = false;
  final changes = <bool>[];
  final notificationCalls = <String>[];

  setUp(() {
    enabled = false;
    changes.clear();
    notificationCalls.clear();
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    AlarmNotificationService.instance.configure(
      loadTasks: () async => [],
      loadTask: (_) async => null,
      account: () => null,
      requireOptIn: true,
    );
    messenger
      ..setMockMethodCallHandler(alarmChannel, (call) async {
        switch (call.method) {
          case 'areTaskRemindersEnabled':
            return enabled;
          case 'setTaskRemindersEnabled':
            enabled = call.arguments as bool;
            changes.add(enabled);
            return null;
          default:
            throw MissingPluginException(call.method);
        }
      })
      ..setMockMethodCallHandler(notificationChannel, (call) async {
        notificationCalls.add(call.method);
        return null;
      });
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(alarmChannel, null)
      ..setMockMethodCallHandler(notificationChannel, null);
  });

  const app = MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SettingsTaskReminderTile()),
  );
  final reminderSwitch = find.byType(CupertinoSwitch);

  testWidgets('取消提醒告知后开关保持关闭', (tester) async {
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(tester.widget<CupertinoSwitch>(reminderSwitch).value, isFalse);

    await tester.tap(reminderSwitch);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(tester.widget<CupertinoSwitch>(reminderSwitch).value, isFalse);
    expect(changes, isEmpty);
    expect(notificationCalls, isEmpty);
  });

  testWidgets('关闭成功后开关同步更新', (tester) async {
    enabled = true;
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(tester.widget<CupertinoSwitch>(reminderSwitch).value, isTrue);

    await tester.tap(reminderSwitch);
    await tester.pumpAndSettle();

    expect(changes, [false]);
    expect(notificationCalls, ['cancelAllPendingNotifications']);
    expect(tester.widget<CupertinoSwitch>(reminderSwitch).value, isFalse);
  });
}
