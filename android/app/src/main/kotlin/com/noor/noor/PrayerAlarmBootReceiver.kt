package com.noor.noor

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.workDataOf
import dev.fluttercommunity.workmanager.BackgroundWorker

internal object PrayerAlarmRefreshWork {
    private const val UNIQUE_WORK = "noor.prayer.alarm.refresh"
    private const val DART_TASK = "noor.prayer.refresh"

    fun enqueue(context: Context) {
        try {
            val requestId = System.currentTimeMillis().toString()
            val rebuild = OneTimeWorkRequestBuilder<BackgroundWorker>()
                .setInputData(
                    workDataOf(
                        BackgroundWorker.DART_TASK_KEY to DART_TASK,
                        "payload_request_id" to requestId,
                    ),
                )
                .build()
            val arm = OneTimeWorkRequestBuilder<PrayerAlarmArmWorker>()
                .setInputData(workDataOf("request_id" to requestId))
                .build()
            WorkManager.getInstance(context)
                .beginUniqueWork(UNIQUE_WORK, ExistingWorkPolicy.REPLACE, rebuild)
                .then(arm)
                .enqueue()
        } catch (error: Exception) {
            Log.w("NoorPrayerAlarm", "Background schedule refresh could not be queued", error)
            PrayerAlarmScheduler.scheduleNext(context)
        }
    }
}

class PrayerAlarmBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                // Keep the last valid alarm armed while the recalculation runs.
                // The dependent native worker replaces it only after Dart has
                // rebuilt the schedule successfully.
                PrayerAlarmScheduler.scheduleNext(context)
                PrayerAlarmRefreshWork.enqueue(context)
            }
        }
    }
}
