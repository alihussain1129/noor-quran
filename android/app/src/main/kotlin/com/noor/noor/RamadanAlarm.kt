package com.noor.noor

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build

/** Suhoor and iftar alarms: they ring like an alarm clock until stopped. */
internal object RamadanAlarm {
    const val CHANNEL_ID = "noor_ramadan_alarm"
    const val FALLBACK_CHANNEL_ID = "noor_ramadan_alarm_backup"
    const val ACTION_STOP = "com.noor.noor.STOP_RAMADAN_ALARM"
    const val NOTIFICATION_ID = 4120

    /** The tone the person picked, or null to use the phone's default alarm. */
    fun chosenTone(context: Context, key: String = "tone"): Uri? =
        context.getSharedPreferences("noor_alarm", Context.MODE_PRIVATE)
            .getString(key, null)
            ?.let { Uri.parse(it) }

    fun alarmUri(): Uri =
        RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

    fun alarmAttributes(): AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    private fun manager(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = manager(context)
        // The service plays the sound itself, so this channel is silent.
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Suhoor and iftar alarm", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Rings like an alarm clock at suhoor and iftar"
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            },
        )
        // Backup: Android plays the alarm sound if the ringing service cannot start.
        nm.createNotificationChannel(
            NotificationChannel(FALLBACK_CHANNEL_ID, "Suhoor and iftar alarm (backup)", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Used only when the ringing alarm cannot start"
                setSound(alarmUri(), alarmAttributes())
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 800, 600, 800, 600)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            },
        )
    }

    fun start(context: Context, id: String, title: String, body: String) {
        ensureChannels(context)
        val intent = Intent(context, RamadanAlarmService::class.java)
            .putExtra("id", id)
            .putExtra("title", title)
            .putExtra("body", body)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        } catch (_: Exception) {
            postFallback(context, title, body)
        }
    }

    fun stop(context: Context) {
        context.stopService(Intent(context, RamadanAlarmService::class.java))
        manager(context).cancel(NOTIFICATION_ID)
    }

    fun postFallback(context: Context, title: String, body: String) {
        ensureChannels(context)
        val n = buildNotification(context, FALLBACK_CHANNEL_ID, title, body)
        n.flags = n.flags or Notification.FLAG_INSISTENT
        manager(context).notify(NOTIFICATION_ID, n)
    }

    fun buildNotification(context: Context, channelId: String, title: String, body: String): Notification {
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val openApp = PendingIntent.getActivity(
            context,
            4108,
            Intent(context, MainActivity::class.java).apply {
                this.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            flags,
        )
        val stop = PendingIntent.getService(
            context,
            4121,
            Intent(context, RamadanAlarmService::class.java).setAction(ACTION_STOP),
            flags,
        )
        val full = PendingIntent.getActivity(
            context,
            4122,
            Intent(context, AlarmActivity::class.java).apply {
                this.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("title", title)
                putExtra("body", body)
            },
            flags,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        @Suppress("DEPRECATION")
        val stopAction = Notification.Action.Builder(
            android.R.drawable.ic_menu_close_clear_cancel,
            "Stop",
            stop,
        ).build()
        return builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(openApp)
            .setFullScreenIntent(full, true)
            .addAction(stopAction)
            .build()
    }
}
