package com.noor.noor

import android.app.WallpaperManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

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
                                val file = NoorWallpaperStore.layerFile(this)
                                if (layer != null) {
                                    val tmp = File(filesDir, "noor_ayah_layer.tmp")
                                    tmp.writeBytes(layer)
                                    if (!tmp.renameTo(file)) {
                                        file.delete()
                                        tmp.renameTo(file)
                                    }
                                } else {
                                    file.delete()
                                }
                                getSharedPreferences(NoorWallpaperStore.PREFS, Context.MODE_PRIVATE)
                                    .edit()
                                    .putString(NoorWallpaperStore.KEY, json)
                                    .apply()
                                result.success(true)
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
    }
}
