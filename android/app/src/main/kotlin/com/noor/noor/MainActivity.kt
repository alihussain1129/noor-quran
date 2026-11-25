package com.noor.noor

import android.app.WallpaperManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.graphics.BitmapFactory
import android.os.Build
import java.io.File
import java.io.FileOutputStream
import java.nio.file.Files
import java.nio.file.StandardCopyOption

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.noor.noor/live_wallpaper")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveContent" -> {
                        val json = call.argument<String>("json")
                        if (json == null) {
                            result.error("bad_args", "json is required", null)
                        } else {
                            try {
                                val layer = call.argument<ByteArray>("layer")
                                if (!installLayer(layer)) {
                                    result.success(false)
                                } else {
                                    val saved = getSharedPreferences(NoorWallpaperStore.PREFS, Context.MODE_PRIVATE)
                                        .edit()
                                        .putString(NoorWallpaperStore.KEY, json)
                                        .commit()
                                    result.success(saved)
                                }
                            } catch (e: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    "saveBackground" -> {
                        try {
                            val bytes = call.argument<ByteArray>("png")
                            val file = NoorWallpaperStore.backgroundFile(this)
                            if (bytes != null) {
                                val tmp = File(filesDir, "noor_background.tmp")
                                tmp.writeBytes(bytes)
                                if (!tmp.renameTo(file)) {
                                    file.delete()
                                    tmp.renameTo(file)
                                }
                            } else {
                                file.delete()
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "generationRoot" -> {
                        try {
                            result.success(NoorWallpaperStore.generationRoot(this).absolutePath)
                        } catch (e: Exception) {
                            result.success(null)
                        }
                    }
                    "openPicker" -> {
                        val component = ComponentName(this, NoorWallpaperService::class.java)
                        try {
                            val intent = Intent(WallpaperManager.ACTION_CHANGE_LIVE_WALLPAPER)
                                .putExtra(WallpaperManager.EXTRA_LIVE_WALLPAPER_COMPONENT, component)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                startActivity(Intent(WallpaperManager.ACTION_LIVE_WALLPAPER_CHOOSER))
                                result.success(true)
                            } catch (e2: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    "isActive" -> {
                        val info = WallpaperManager.getInstance(this).wallpaperInfo
                        val mine = ComponentName(this, NoorWallpaperService::class.java)
                        result.success(info != null && info.component == mine)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.noor.noor/prayer_alarms")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedule" -> {
                        val json = call.argument<String>("alarmsJson")
                        if (json == null) {
                            result.error("bad_args", "alarmsJson is required", null)
                        } else if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                                android.content.pm.PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(
                                arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
                                4109,
                            )
                            result.success("notification_permission_required")
                        } else {
                            result.success(PrayerAlarmScheduler.schedule(this, json))
                        }
                    }
                    "status" -> {
                        val nm = getSystemService(NOTIFICATION_SERVICE)
                            as android.app.NotificationManager
                        val am = getSystemService(ALARM_SERVICE)
                            as android.app.AlarmManager
                        val pm = getSystemService(POWER_SERVICE)
                            as android.os.PowerManager
                        result.success(
                            mapOf(
                                "notifications" to nm.areNotificationsEnabled(),
                                "exactAlarm" to (Build.VERSION.SDK_INT < 31 ||
                                    am.canScheduleExactAlarms()),
                                "batteryUnrestricted" to
                                    pm.isIgnoringBatteryOptimizations(packageName),
                            ),
                        )
                    }
                    "openExactAlarmSettings" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= 31) {
                                startActivity(
                                    android.content.Intent(
                                        android.provider.Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                        android.net.Uri.parse("package:$packageName"),
                                    ),
                                )
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "openBatterySettings" -> {
                        try {
                            startActivity(
                                android.content.Intent(
                                    android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS,
                                ),
                            )
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "testRing" -> {
                        try {
                            RamadanAlarm.start(
                                this,
                                "test",
                                "Noor \u2022 Test alarm",
                                "This is how the Suhoor and Iftar alarms will ring.",
                            )
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "pickPrayerTone" -> {
                        try {
                            startActivity(
                                android.content.Intent(this, RingtonePickActivity::class.java)
                                    .putExtra("kind", "prayer"),
                            )
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "testPrayerRing" -> {
                        try {
                            RamadanAlarm.start(
                                this,
                                "test_prayer",
                                "Noor \u2022 Test prayer alarm",
                                "This is how the prayer alarm will ring.",
                            )
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "pickTone" -> {
                        try {
                            startActivity(android.content.Intent(this, RingtonePickActivity::class.java))
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "cancel" -> {
                        PrayerAlarmScheduler.cancel(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Installs the content layer without ever destroying the working one.
     * A null layer removes the old image (legacy ayah fallback). Anything
     * else must be a real PNG, is written and synced to a temp file first,
     * then moved over the old file. If any step fails the old file stays.
     */
    private fun installLayer(layer: ByteArray?): Boolean {
        val file = NoorWallpaperStore.layerFile(this)
        if (layer == null) {
            return !file.exists() || file.delete()
        }
        val isPng = layer.size > 8 &&
            layer[0] == 0x89.toByte() &&
            layer[1] == 0x50.toByte() &&
            layer[2] == 0x4E.toByte() &&
            layer[3] == 0x47.toByte()
        if (!isPng) return false
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(layer, 0, layer.size, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return false

        val tmp = File(filesDir, "noor_ayah_layer.tmp")
        return try {
            FileOutputStream(tmp).use { out ->
                out.write(layer)
                out.flush()
                out.fd.sync()
            }
            if (tmp.length() != layer.size.toLong()) {
                tmp.delete()
                false
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Files.move(
                    tmp.toPath(),
                    file.toPath(),
                    StandardCopyOption.ATOMIC_MOVE,
                    StandardCopyOption.REPLACE_EXISTING,
                )
                true
            } else if (tmp.renameTo(file)) {
                true
            } else {
                tmp.delete()
                false
            }
        } catch (e: Exception) {
            tmp.delete()
            false
        }

    }
}
