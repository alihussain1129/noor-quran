package com.noor.noor

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator

/** Plays the alarm sound in a loop until Stop is pressed or 2 minutes pass. */
class RamadanAlarmService : Service() {
    private var player: MediaPlayer? = null
    private var toneKey = "tone"
    private var vibrator: Vibrator? = null
    private val handler = Handler(Looper.getMainLooper())
    private val autoStop = Runnable { RamadanAlarm.stop(this) }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == RamadanAlarm.ACTION_STOP) {
            RamadanAlarm.stop(this)
            stopSelf()
            return START_NOT_STICKY
        }
        val title = intent?.getStringExtra("title") ?: "Noor"
        val body = intent?.getStringExtra("body") ?: ""
        val rid = intent?.getStringExtra("id") ?: ""
        toneKey = if (rid.startsWith("suhoor_") || rid.startsWith("iftar_") || rid == "test") {
            "tone"
        } else {
            "tone_prayer"
        }
        RamadanAlarm.ensureChannels(this)
        val notification = RamadanAlarm.buildNotification(this, RamadanAlarm.CHANNEL_ID, title, body)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    RamadanAlarm.NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
                )
            } else {
                startForeground(RamadanAlarm.NOTIFICATION_ID, notification)
            }
        } catch (_: Exception) {
            RamadanAlarm.postFallback(this, title, body)
            stopSelf()
            return START_NOT_STICKY
        }
        startSound()
        startVibration()
        handler.removeCallbacks(autoStop)
        handler.postDelayed(autoStop, 120_000L)
        return START_NOT_STICKY
    }

    private fun startSound() {
        try {
            player?.release()
            val uri = RamadanAlarm.chosenTone(this, toneKey)
                ?: RingtoneManager.getActualDefaultRingtoneUri(this, RingtoneManager.TYPE_ALARM)
                ?: RamadanAlarm.alarmUri()
            val mp = MediaPlayer()
            mp.setAudioAttributes(RamadanAlarm.alarmAttributes())
            mp.setDataSource(this, uri)
            mp.isLooping = true
            mp.prepare()
            mp.start()
            player = mp
        } catch (_: Exception) {
            player = null
        }
    }

    @Suppress("DEPRECATION")
    private fun startVibration() {
        try {
            val v = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
            vibrator = v
            val pattern = longArrayOf(0, 800, 600)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                v.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                v.vibrate(pattern, 0)
            }
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        handler.removeCallbacks(autoStop)
        try {
            player?.stop()
        } catch (_: Exception) {
        }
        player?.release()
        player = null
        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        }
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
