package com.noor.noor

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray

internal object PrayerAlarmScheduler {
    private const val PREFS = "noor_prayer_alarm_store"
    private const val KEY_SCHEDULE = "schedule_json"
    private const val REQUEST_CODE = 4107
    private const val CHANNEL_ID = "noor_prayer_times"

    fun schedule(context: Context, json: String): String {
        val alarms = try {
            JSONArray(json)
        } catch (_: Exception) {
            return "invalid_schedule"
        }
        if (alarms.length() == 0) return "no_future_prayers"

        // Persist before arming so Android can restore the next alarm after boot.
        val persisted = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SCHEDULE, json)
            .commit()
        if (!persisted) return "storage_unavailable"

        val exactAllowed = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager)
                .canScheduleExactAlarms()
        scheduleNext(context)
        return if (exactAllowed) "scheduled" else "scheduled_inexact"
    }

    fun cancel(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val operation = pendingIntent(context)
        alarmManager.cancel(operation)
        operation.cancel()
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .remove(KEY_SCHEDULE)
            .apply()
    }

    fun scheduleNext(context: Context, minFutureMillis: Long = System.currentTimeMillis()) {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_SCHEDULE, null) ?: return
        val now = minFutureMillis
        val next = try {
            val items = JSONArray(raw)
            (0 until items.length())
                .mapNotNull { index ->
                    val item = items.optJSONObject(index) ?: return@mapNotNull null
                    val timestamp = item.optLong("timestamp", 0L)
                    if (timestamp <= now) null else item
                }
                .minByOrNull { it.optLong("timestamp", Long.MAX_VALUE) }
        } catch (_: Exception) {
            null
        } ?: run {
            cancel(context)
            return
        }

        val intent = Intent(context, PrayerAlarmReceiver::class.java).apply {
            putExtra("id", next.optString("id", "prayer"))
            putExtra("title", next.optString("title", "Prayer time"))
            putExtra("body", next.optString("body", "It is time for prayer."))
            putExtra("ring", next.optBoolean("ring", false))
        }
        val operation = PendingIntent.getBroadcast(
            context,
            REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val at = next.optLong("timestamp")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                !alarmManager.canScheduleExactAlarms()
            ) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation)
            } else {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation)
            }
        } else {
            alarmManager.setExact(AlarmManager.RTC_WAKEUP, at, operation)
        }
    }

    fun showNotification(context: Context, id: String, title: String, body: String) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Prayer times",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply { description = "Prayer time reminders from Noor" },
            )
        }
        val openApp = PendingIntent.getActivity(
            context,
            4108,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val notification = builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(openApp)
            .build()
        manager.notify(id.hashCode(), notification)
    }

    private fun pendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, PrayerAlarmReceiver::class.java)
        return PendingIntent.getBroadcast(
            context,
            REQUEST_CODE,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: PendingIntent.getBroadcast(
            context,
            REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
