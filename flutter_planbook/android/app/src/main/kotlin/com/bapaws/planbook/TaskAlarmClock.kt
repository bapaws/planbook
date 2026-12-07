package com.bapaws.planbook

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

internal fun registerTaskAlarmClockChannel(context: Context, messenger: BinaryMessenger) {
    MethodChannel(messenger, "planbook/task_alarm").setMethodCallHandler { call, result ->
        if (call.method != "setAlarmClockEntry") {
            result.notImplemented()
            return@setMethodCallHandler
        }
        val id = call.argument<Number>("id")
        val time = call.argument<Number>("epochMillis")
        result.success(
            id != null && time != null && setAlarmClockEntry(context, id.toInt(), time.toLong()),
        )
    }
}

private fun setAlarmClockEntry(context: Context, id: Int, epochMillis: Long): Boolean {
    // 插件的触发时间只精确到秒，已到点时不要重新登记同一投递。
    if (epochMillis / 1000 <= System.currentTimeMillis() / 1000) return false
    val receiver = Intent().setClassName(
        context.packageName,
        "com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver",
    )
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
