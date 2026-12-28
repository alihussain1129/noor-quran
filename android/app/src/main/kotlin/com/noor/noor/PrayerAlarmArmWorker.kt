package com.noor.noor

import android.content.Context
import androidx.work.Worker
import androidx.work.WorkerParameters

class PrayerAlarmArmWorker(
    appContext: Context,
    workerParams: WorkerParameters,
) : Worker(appContext, workerParams) {
    override fun doWork(): Result {
        val requestId = inputData.getString("request_id") ?: return Result.failure()
        val preferences = applicationContext.getSharedPreferences(
            "FlutterSharedPreferences",
            Context.MODE_PRIVATE,
        )
        val publishedRequestId = preferences.getString(
            "flutter.noor.prayer.background_request_id",
            null,
        )
        // A newer system-change broadcast superseded this worker.
        if (publishedRequestId != requestId) return Result.success()

        val json = preferences.getString(
            "flutter.noor.prayer.background_schedule_json",
            null,
        ) ?: return Result.retry()

        return try {
            if (json == "[]") {
                PrayerAlarmScheduler.cancel(applicationContext)
            } else {
                val status = PrayerAlarmScheduler.schedule(applicationContext, json)
                if (status != "scheduled" && status != "scheduled_inexact") {
                    return Result.retry()
                }
            }
            preferences.edit()
                .remove("flutter.noor.prayer.background_schedule_json")
                .remove("flutter.noor.prayer.background_request_id")
                .apply()
            Result.success()
        } catch (_: Exception) {
            Result.retry()
        }
    }
}
