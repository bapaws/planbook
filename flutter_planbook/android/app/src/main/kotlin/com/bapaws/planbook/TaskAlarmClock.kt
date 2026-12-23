package com.bapaws.planbook

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
import com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

internal fun registerTaskAlarmClockChannel(context: Context, messenger: BinaryMessenger) {
    MethodChannel(messenger, "planbook/task_alarm").setMethodCallHandler { call, result ->
        when (call.method) {
            "areTaskRemindersEnabled" -> result.success(areTaskRemindersEnabled(context))
            "setTaskRemindersEnabled" -> {
                val enabled = call.arguments as? Boolean
                if (enabled == null) {
                    result.error("invalid_argument", "缺少任务提醒开关状态", null)
                } else {
                    setTaskRemindersEnabled(context, enabled)
                    result.success(null)
                }
            }
            "setAlarmClockEntry" -> {
                val id = call.argument<Number>("id")
                val time = call.argument<Number>("epochMillis")
                result.success(
                    id != null && time != null && setAlarmClockEntry(context, id.toInt(), time.toLong()),
                )
            }
            else -> result.notImplemented()
        }
    }
}

private fun taskReminderReceivers(context: Context) = listOf(
    ComponentName(context, ScheduledNotificationReceiver::class.java),
    ComponentName(context, ScheduledNotificationBootReceiver::class.java),
)

private fun areTaskRemindersEnabled(context: Context): Boolean =
    taskReminderReceivers(context).all { receiver ->
        context.packageManager.getComponentEnabledSetting(receiver) ==
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED
    }

private fun setTaskRemindersEnabled(context: Context, enabled: Boolean) {
    // 国内渠道的清单默认关闭。让系统持久化用户选择，开机和更新时无需启动 Flutter 检查。
    val state = if (enabled) {
        PackageManager.COMPONENT_ENABLED_STATE_ENABLED
    } else {
        PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
    }
    val packageManager = context.packageManager
    val flags = PackageManager.DONT_KILL_APP
    val receivers = taskReminderReceivers(context)
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        packageManager.setComponentEnabledSettings(
            receivers.map { PackageManager.ComponentEnabledSetting(it, state, flags) },
        )
    } else {
        receivers.forEach { packageManager.setComponentEnabledSetting(it, state, flags) }
    }
}

private fun setAlarmClockEntry(context: Context, id: Int, epochMillis: Long): Boolean {
    // 插件的触发时间只精确到秒，已到点时不要重新登记同一投递。
    if (epochMillis / 1000 <= System.currentTimeMillis() / 1000) return false
    val receiver = Intent(context, ScheduledNotificationReceiver::class.java)
    val delivery = PendingIntent.getBroadcast(
        context, id, receiver, PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
    ) ?: return false
    val launch = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return false
    val show = PendingIntent.getActivity(
        context, id, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
    val alarms = context.getSystemService(AlarmManager::class.java) ?: return false
    return try {
        // 沿用插件的投递 Intent 和通知 ID，系统的下一次闹钟入口只打开 App。
        alarms.setAlarmClock(AlarmManager.AlarmClockInfo(epochMillis, show), delivery)
        true
    } catch (_: SecurityException) {
        false
    }
}
