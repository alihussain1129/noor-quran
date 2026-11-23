package com.noor.noor

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class PrayerAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getStringExtra("id") ?: "prayer"
        val title = intent.getStringExtra("title") ?: "Prayer time"
        val body = intent.getStringExtra("body") ?: "It is time for prayer."
        PrayerAlarmScheduler.showNotification(context, id, title, body)
        PrayerAlarmScheduler.scheduleNext(context, System.currentTimeMillis() + 60_000L)
    }
}
