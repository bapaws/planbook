import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:database_planbook_api/task/recurrence_rule_calculator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:jiffy/jiffy.dart';
import 'package:path_provider/path_provider.dart';
import 'package:planbook_api/planbook_api.dart';
import 'package:planbook_notification/task/alarm_reservation_store.dart';
import 'package:planbook_notification/task/task_alarm_scheduler.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

const AndroidScheduleMode _inexactMode =
    AndroidScheduleMode.inexactAllowWhileIdle;
const _taskAlarmChannel = MethodChannel('planbook/task_alarm');

/// 为任务的 [EventAlarm] 调度本地通知，在闹钟触发时提醒用户。
///
/// 通过 [AlarmNotificationService.instance] 获取单例。插件在首次请求权限、
/// 调度或取消闹钟时初始化。
///
/// 使用时机：
/// - 保存任务后：调用 [scheduleForTask]
/// - 删除任务后：调用 [cancelForTask]
/// - 启动、恢复前台或同步任务后：调用 [reconcileAll]
class AlarmNotificationService implements TaskAlarmScheduler {
  AlarmNotificationService._();

  static final AlarmNotificationService instance = AlarmNotificationService._();

  static const _channelId = 'task_alarm';

  /// 渠道名称与描述，供应用层注入国际化文案；未设置时使用默认中文。
  String? _channelName;
  String? _channelDescription;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _useSystemAlarm = false;
  bool _requiresOptIn = false;
  bool _clearedWhileDisabled = false;
  bool _refreshAndroidAtStartup = true;
  Future<void>? _initializing;
  Future<AlarmReservationReconciler>? _reconciler;
  Future<List<Task>> Function()? _loadTasks;
  Future<Task?> Function(String)? _loadTask;
  String? Function()? _account;
  final _queue = AlarmRequestQueue(
    onError: (error, stack) {
      // 原调用多为 unawaited；保留失败意图，下次全量校正继续重试。
      debugPrint('AlarmNotificationService: $error\n$stack');
    },
  );

  /// 由 composition root 注入权威本地数据，不能用过期页面快照重建预约。
  void configure({
    required Future<List<Task>> Function() loadTasks,
    required Future<Task?> Function(String) loadTask,
    required String? Function() account,
    bool useSystemAlarm = false,
    bool requireOptIn = false,
  }) {
    _loadTasks = loadTasks;
    _loadTask = loadTask;
    _account = account;
    _useSystemAlarm = useSystemAlarm;
    _requiresOptIn = requireOptIn;
  }

  bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  bool get requiresOptIn => _requiresOptIn;

  Future<bool> areRemindersEnabled() async =>
      !_requiresOptIn ||
      (await _taskAlarmChannel.invokeMethod<bool>('areTaskRemindersEnabled') ??
          false);

  Future<bool> setRemindersEnabled({required bool enabled}) async {
    if (!_requiresOptIn) return true;
    await _enqueue('reminder-consent', () async {
      if (enabled && !await areRemindersEnabled()) {
        // 先清理升级前或上次关闭时遗留的系统预约，再打开接收器。
        await _clearDisabledReminders();
      }
      await _taskAlarmChannel.invokeMethod<void>(
        'setTaskRemindersEnabled',
        enabled,
      );
      _clearedWhileDisabled = false;
      await _performAll(_account?.call());
    });
    return await areRemindersEnabled() == enabled;
  }

  Future<void> _clearDisabledReminders() async {
    if (_clearedWhileDisabled) return;
    await _plugin.cancelAllPendingNotifications();
    _clearedWhileDisabled = true;
  }

  /// 设置通知渠道的本地化名称与描述（应在进入主页等有 l10n 的时机调用）。
  void setChannelStrings({String? name, String? description}) {
    if (name != null) _channelName = name;
    if (description != null) _channelDescription = description;
  }

  String get _effectiveChannelName => _channelName ?? '任务提醒';
  String get _effectiveChannelDescription => _channelDescription ?? '任务开始前的提醒';

  /// 不请求通知权限；权限在 [requestPermissionIfNeeded] 中按需请求。
  Future<void> _initialize() {
    if (_initialized) return Future.value();
    return _initializing ??= _initializeOnce().whenComplete(() {
      _initializing = null;
    });
  }

  Future<void> _initializeOnce() async {
    if (kIsWeb) {
      _initialized = true;
      return;
    }
    if (!Platform.isAndroid && !Platform.isIOS) {
      _initialized = true;
      return;
    }

    tz_data.initializeTimeZones();
    final timeZoneName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timeZoneName));

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/launcher_icon',
    );
    // 不在 init 时请求权限，避免未登录或首次启动就弹窗；由 [requestPermissionIfNeeded] 按需请求
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );
    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onDidReceiveNotificationResponse,
    );

    final androidChannel = AndroidNotificationChannel(
      _channelId,
      _effectiveChannelName,
      description: _effectiveChannelDescription,
      importance: Importance.high,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(androidChannel);

    _initialized = true;
  }

  void _onDidReceiveNotificationResponse(NotificationResponse response) {
    // 可选：根据 response.payload 跳转到任务详情
  }

  /// 按需请求通知权限。应在用户点击「提醒」按钮时调用。
  /// 首次调用会先延迟初始化插件，再请求权限。
  /// 返回 true 表示已授权，false 表示未授权，null 表示非移动端或未初始化。
  Future<bool?> requestPermissionIfNeeded() async {
    await _initialize();

    if (!_initialized || kIsWeb) return null;
    if (Platform.isAndroid) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      return _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.areNotificationsEnabled();
    }
    if (Platform.isIOS) {
      return _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, sound: true, badge: true);
    }
    return null;
  }

  Future<AlarmReservationReconciler> _getReconciler() async {
    await _initialize();
    return _reconciler ??= _createReconciler().catchError((
      Object error,
      StackTrace stack,
    ) {
      _reconciler = null;
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<AlarmReservationReconciler> _createReconciler() async {
    final directory = await getApplicationSupportDirectory();
    return AlarmReservationReconciler(
      store: FileAlarmReservationStore(
        File('${directory.path}/task_alarm_reservations_v1.json'),
      ),
      pending: () async => {
        for (final item in await _plugin.pendingNotificationRequests())
          item.id: item.payload,
      },
      activeIds: _activeIds,
      cancel: _plugin.cancel,
      schedule: _scheduleOne,
    );
  }

  Future<Set<int>> _activeIds() async {
    try {
      return {
        for (final item in await _plugin.getActiveNotifications())
          if (item.id case final int id) id,
      };
    } on PlatformException catch (error) {
      // Android 5.x 无此系统查询能力，仍保留账本和 pending 列表的碰撞检测。
      if (Platform.isAndroid && error.code == 'unsupported_os_version') {
        return {};
      }
      rethrow;
    }
  }

  void _validate(String? account) {
    if (_account == null || _loadTasks == null || _loadTask == null) {
      throw StateError('提醒服务尚未注入本地数据源');
    }
    if (_account!() != account) throw StateError('提醒账号已变化，停止旧请求');
  }

  Future<void> _enqueue(String key, Future<void> Function() action) {
    return _queue.run(key, action);
  }

  /// 同批校正共用系统列表，实际修改后再核对；启动与前台恢复共用此队列。
  Future<void> reconcileAll() {
    if (!_supported) return Future.value();
    final account = _account?.call();
    return _enqueue('all', () => _performAll(account));
  }

  Future<void> _performAll(String? account, {String? excludedTaskId}) async {
    if (!await areRemindersEnabled()) {
      await _clearDisabledReminders();
      return;
    }
    _validate(account);
    final tasks = await _loadTasks!();
    _validate(account);
    await _reconcileTasks(
      tasks.where((t) => t.id != excludedTaskId).toList(),
      account: account,
      full: true,
      scopes: {},
    );
  }

  Future<AndroidScheduleMode?> _androidMode() async {
    if (!Platform.isAndroid) return null;
    if (_useSystemAlarm) {
      try {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        if (await android?.canScheduleExactNotifications() ?? false) {
          return AndroidScheduleMode.alarmClock;
        }
      } on PlatformException {
        // 旧系统或厂商接口不可用时继续提供普通提醒。
      }
    }
    return _inexactMode;
  }

  Future<void> _reconcileTasks(
    List<Task> tasks, {
    required String? account,
    required bool full,
    required Set<String> scopes,
  }) async {
    final reconciler = await _getReconciler();
    final serialized = tasks.map((task) => task.toJson()).toList();
    final refresh = Platform.isAndroid && full && _refreshAndroidAtStartup;
    final mode = await _androidMode();

    Future<void> reconcile(AndroidScheduleMode? scheduleMode) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final plans = await compute(
        buildAlarmPlans,
        (
          tasks: serialized,
          now: now,
          zone: tz.local.name,
          androidScheduleMode: scheduleMode,
        ),
        debugLabel: 'task-alarm-plans',
      );
      await reconciler.reconcile(
        plans,
        full: full,
        scopes: scopes,
        validate: () => _validate(account),
        refreshFuture: refresh,
        keepPending: !Platform.isAndroid || serialized.isEmpty
            ? null
            : (pending) {
                if (pending.isEmpty) return Future.value(<String>{});
                return compute(
                  validPendingAlarmKeys,
                  (tasks: serialized, pending: pending, now: now),
                  debugLabel: 'task-alarms-pending-delivery',
                );
              },
      );
    }

    try {
      await reconcile(mode);
    } on PlatformException catch (error) {
      // 系统权限可能在检查与实际排程之间被撤销，沿用原通知 ID 重新提交。
      if (mode != AndroidScheduleMode.alarmClock ||
          error.code != 'exact_alarms_not_permitted') {
        rethrow;
      }
      await reconcile(_inexactMode);
    }
    if (refresh) _refreshAndroidAtStartup = false;
  }

  @override
  Future<void> scheduleForTask(Task task) {
    if (!_supported) return Future.value();
    final account = _account?.call();
    if (task.userId != account) return Future.value();
    return _requestTask(task.id, account, cancel: false);
  }

  @override
  Future<void> cancelForTask(String taskId) {
    if (!_supported) return Future.value();
    return _requestTask(taskId, _account?.call(), cancel: true);
  }

  Future<void> _requestTask(
    String taskId,
    String? account, {
    required bool cancel,
  }) => _enqueue(
    jsonEncode([account, taskId]),
    () async {
      if (!await areRemindersEnabled()) return;
      _validate(account);
      final reconciler = await _getReconciler();
      if (await reconciler.needsMigration()) {
        await _performAll(account, excludedTaskId: cancel ? taskId : null);
      }
      _validate(account);
      final task = cancel ? null : await _loadTask!(taskId);
      final tasks =
          task != null && task.userId == account && task.deletedAt == null
          ? [task]
          : <Task>[];
      await _reconcileTasks(
        tasks,
        account: account,
        full: false,
        scopes: {
          jsonEncode([account, taskId]),
        },
      );
    },
  );

  Future<void> _scheduleOne(int id, AlarmPlan plan) async {
    if (_requiresOptIn && !await areRemindersEnabled()) {
      throw StateError('任务提醒已关闭，停止预约');
    }
    final date = DateTime.fromMillisecondsSinceEpoch(plan.at, isUtc: true);
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _effectiveChannelName,
        channelDescription: _effectiveChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
    // 失败必须回到协调器，不能把失败记录成预约成功。
    await _plugin.zonedSchedule(
      id,
      plan.title,
      null,
      tz.TZDateTime.from(date, tz.local),
      details,
      payload: plan.payload,
      androidScheduleMode: plan.androidScheduleMode ?? _inexactMode,
    );
    if (plan.androidScheduleMode == AndroidScheduleMode.alarmClock) {
      try {
        await _taskAlarmChannel.invokeMethod<bool>('setAlarmClockEntry', {
          'id': id,
          'epochMillis': plan.at,
        });
      } on PlatformException {
        // 状态栏入口设置失败时，插件已登记的系统闹钟仍会尝试投递。
      } on MissingPluginException {
        // 独立引擎没有应用的原生入口时，保留插件登记的闹钟。
      }
    }
    // 桌面小组件可能从独立引擎调度，撤回同时关闭开关时刚提交的预约。
    if (_requiresOptIn && !await areRemindersEnabled()) {
      await _plugin.cancel(id);
      throw StateError('任务提醒已关闭，撤回预约');
    }
  }
}

typedef AlarmPlanInput = ({
  List<Map<String, dynamic>> tasks,
  int now,
  String zone,
  AndroidScheduleMode? androidScheduleMode,
});

/// 纯计算可在工作 isolate 执行；保留原 60 天、最多 50 个实例的预约范围。
List<AlarmPlan> buildAlarmPlans(AlarmPlanInput input) {
  final now = Jiffy.parseFromMillisecondsSinceEpoch(input.now);
  final plans = <AlarmPlan>[];
  for (final json in input.tasks) {
    final task = Task.fromJson(json);
    final start = task.startAt ?? task.dueAt;
    if (start == null || task.alarms.isEmpty || task.deletedAt != null) {
      continue;
    }
    final days = task.recurrenceRule == null
        ? [start]
        : RecurrenceRuleCalculator.generateOccurrences(
            rule: task.recurrenceRule!,
            startDate: start,
            rangeStart: now.startOf(Unit.day),
            rangeEnd: now.add(days: 60),
          ).take(50).map((day) => _occurrenceStart(day, task, start)).toList();
    for (final occurrence in days) {
      final duplicates = <String, int>{};
      for (final alarm in task.alarms) {
        final configuration = jsonEncode(alarm.toJson());
        final ordinal = duplicates.update(
          configuration,
          (n) => n + 1,
          ifAbsent: () => 0,
        );
        final at = alarm.resolveTriggerTime(
          occurrence,
          isAllDay: task.isAllDay,
        );
        if (at == null || !at.isAfter(now)) continue;
        final key = jsonEncode([
          task.userId,
          task.id,
          occurrence.dateTime.toUtc().toIso8601String(),
          configuration,
          ordinal,
        ]);
        final millis = at.dateTime.millisecondsSinceEpoch;
        plans.add(
          AlarmPlan(
            key: key,
            scope: jsonEncode([task.userId, task.id]),
            title: task.title,
            at: millis,
            androidScheduleMode: input.androidScheduleMode,
            payload: jsonEncode({
              'v': 1,
              'key': key,
              'at': millis,
              'title': task.title,
              'zone': input.zone,
              // Android 插件的待触发列表来自缓存。调度模式纳入比较，
              // 让旧预约沿用原 ID 重新提交给系统。
              if (input.androidScheduleMode case final mode?)
                'androidScheduleMode': mode.name,
            }),
          ),
        );
      }
    }
  }
  return plans;
}

Jiffy _occurrenceStart(Jiffy day, Task task, Jiffy start) {
  final midnight = day.startOf(Unit.day);
  return task.isAllDay
      ? midnight
      : midnight.add(
          hours: start.hour,
          minutes: start.minute,
          seconds: start.second,
        );
}

/// 校验已到点但仍在 Android 待投递列表里的预约，避免重排时取消有效提醒。
Set<String> validPendingAlarmKeys(
  ({
    List<Map<String, dynamic>> tasks,
    Map<String, String> pending,
    int now,
  })
  input,
) {
  final tasks = {
    for (final json in input.tasks) json['id']: Task.fromJson(json),
  };
  final kept = <String>{};
  for (final entry in input.pending.entries) {
    if (_decodeAlarmJson(entry.value) case {
      'v': 1,
      'key': final String key,
      'at': final int at,
    } when key == entry.key && at <= input.now) {
      if (_matchesPendingAlarm(tasks, key, at)) kept.add(key);
    }
  }
  return kept;
}

bool _matchesPendingAlarm(Map<Object?, Task> tasks, String key, int at) {
  if (_decodeAlarmJson(key) case [
    final String? account,
    final String id,
    final String occurrenceKey,
    final String configuration,
    final int ordinal,
  ]) {
    final task = tasks[id];
    if (task == null || task.deletedAt != null || task.userId != account) {
      return false;
    }
    final start = task.startAt ?? task.dueAt;
    final date = DateTime.tryParse(occurrenceKey);
    if (start == null || date == null || ordinal < 0) return false;
    final occurrence = Jiffy.parseFromDateTime(date.toLocal());
    if (!_matchesOccurrence(task, start, occurrence)) return false;
    final alarms = task.alarms
        .where((alarm) => jsonEncode(alarm.toJson()) == configuration)
        .skip(ordinal);
    return alarms.firstOrNull
            ?.resolveTriggerTime(occurrence, isAllDay: task.isAllDay)
            ?.dateTime
            .millisecondsSinceEpoch ==
        at;
  }
  return false;
}

bool _matchesOccurrence(Task task, Jiffy start, Jiffy occurrence) {
  final rule = task.recurrenceRule;
  if (rule == null) return start.dateTime.isAtSameMomentAs(occurrence.dateTime);
  final dates = RecurrenceRuleCalculator.generateOccurrences(
    rule: rule,
    startDate: start,
    rangeStart: occurrence.startOf(Unit.day),
    rangeEnd: occurrence.endOf(Unit.day),
  );
  return dates.any(
    (day) => _occurrenceStart(
      day,
      task,
      start,
    ).dateTime.isAtSameMomentAs(occurrence.dateTime),
  );
}

Object? _decodeAlarmJson(String value) {
  try {
    return jsonDecode(value);
  } on FormatException {
    return null;
  }
}
