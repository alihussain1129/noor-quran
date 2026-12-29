package com.noor.noor

import android.app.WallpaperManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.graphics.BitmapFactory
import android.os.Build
import java.io.File
import java.io.FileOutputStream
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.DataOutputStream
import javax.crypto.Cipher
import javax.crypto.CipherInputStream
import javax.crypto.CipherOutputStream
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec
import java.io.EOFException
import java.io.IOException
import java.security.GeneralSecurityException
import java.security.MessageDigest
import java.security.SecureRandom
import android.provider.DocumentsContract
import android.content.pm.PackageManager

class MainActivity : AudioServiceActivity() {
    private var backupResult: MethodChannel.Result? = null
    private var backupMode: String? = null
    private var backupSourcePath: String? = null
    private var backupPassword: String? = null
    private var pendingAlarmJson: String? = null
    private val backupRequestCode = 0x4E42
    private val backupMagic = byteArrayOf(0x4E, 0x4F, 0x4F, 0x52, 0x42, 0x4B, 0x30, 0x31)
    private val backupIterations = 310_000
    private val maxBackupBytes = 512L * 1024L * 1024L

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == backupRequestCode) {
            val callback = backupResult
            val mode = backupMode
            val password = backupPassword
            val source = backupSourcePath
            backupResult = null
            backupMode = null
            backupPassword = null
            backupSourcePath = null

            if (callback == null) {
                super.onActivityResult(requestCode, resultCode, data)
                return
            }
            if (resultCode != RESULT_OK || data?.data == null) {
                callback.success(null)
                return
            }
            val uri = data.data!!
            // Key derivation (310k PBKDF2 rounds) and file copying must not block the UI thread.
            Thread {
                try {
                    val outcome: Any = when (mode) {
                        "save" -> {
                            encryptBackupToUri(source ?: error("Missing backup source"),
                                password ?: error("Missing backup password"), uri)
                            true
                        }
                        "open" -> decryptBackupFromUri(
                            password ?: error("Missing backup password"), uri).absolutePath
                        else -> throw IllegalStateException("Invalid backup operation")
                    }
                    runOnUiThread { callback.success(outcome) }
                } catch (e: Exception) {
                    val message = friendlyBackupError(e)
                    runOnUiThread { callback.error("backup_failed", message, null) }
                }
            }.start()
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.noor.noor/wallpaper_browser")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openUrl" -> {
                        val rawUrl = call.argument<String>("url")
                        val uri = rawUrl?.let { android.net.Uri.parse(it) }
                        if (uri == null || uri.scheme != "https" || uri.host.isNullOrBlank()) {
                            result.error("invalid_url", "Only secure HTTPS source pages can be opened.", null)
                        } else {
                            try {
                                startActivity(Intent(Intent.ACTION_VIEW, uri))
                                result.success(true)
                            } catch (error: Exception) {
                                result.error("browser_unavailable", error.message ?: "No browser can open this page.", null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.noor.noor/backup")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getFilesDirectory" -> result.success(filesDir.absolutePath)
                    "cleanupBackupTemps" -> {
                        try {
                            cacheDir.listFiles()?.forEach { file ->
                                if (file.name.startsWith("noor-restored-") ||
                                    file.name.startsWith("noor-backup-") ||
                                    file.name.startsWith("noor-validate-")) {
                                    file.deleteRecursively()
                                }
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("backup_temp_cleanup", e.message, null)
                        }
                    }
                    "getNativePreferences" -> {
                        try {
                            val names = listOf("noor_wallpaper", "noor_prayer_alarm_store", "noor_alarm")
                            val snapshot = names.associateWith { name ->
                                getSharedPreferences(name, Context.MODE_PRIVATE).all.mapValues { entry ->
                                    when (val value = entry.value) {
                                        is Set<*> -> value.filterIsInstance<String>()
                                        is Float -> value.toDouble()
                                        else -> value
                                    }
                                }
                            }
                            result.success(snapshot)
                        } catch (e: Exception) {
                            result.error("native_prefs_read", e.message, null)
                        }
                    }
                    "setNativePreferences" -> {
                        try {
                            @Suppress("UNCHECKED_CAST")
                            val snapshot = call.argument<Map<String, Any?>>("preferences")
                                ?: emptyMap()
                            val names = listOf("noor_wallpaper", "noor_prayer_alarm_store", "noor_alarm")
                            for (name in names) {
                                val values = snapshot[name] as? Map<*, *> ?: emptyMap<Any, Any>()
                                val editor = getSharedPreferences(name, Context.MODE_PRIVATE).edit().clear()
                                for ((rawKey, rawValue) in values) {
                                    val key = rawKey as? String ?: continue
                                    when (rawValue) {
                                        is String -> editor.putString(key, rawValue)
                                        is Boolean -> editor.putBoolean(key, rawValue)
                                        is Int -> editor.putInt(key, rawValue)
                                        is Long -> editor.putLong(key, rawValue)
                                        is Double -> editor.putFloat(key, rawValue.toFloat())
                                        is Float -> editor.putFloat(key, rawValue)
                                        is List<*> -> editor.putStringSet(
                                            key,
                                            rawValue.filterIsInstance<String>().toSet(),
                                        )
                                    }
                                }
                                check(editor.commit()) { "Could not restore $name preferences." }
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("native_prefs_write", e.message, null)
                        }
                    }
                    "saveEncryptedBackup" -> {
                        val source = call.argument<String>("sourcePath")
                        val password = call.argument<String>("password")
                        val suggested = call.argument<String>("suggestedName") ?: "Noor-Backup.noorbackup"
                        if (source.isNullOrBlank() || password.isNullOrEmpty() || password.length < 12) {
                            result.error("bad_args", "A backup file and password of at least 12 characters are required.", null)
                        } else if (backupResult != null) {
                            result.error("busy", "Another backup operation is active.", null)
                        } else {
                            backupResult = result
                            backupMode = "save"
                            backupSourcePath = source
                            backupPassword = password
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "application/octet-stream"
                                putExtra(Intent.EXTRA_TITLE, suggested)
                                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            try {
                                startActivityForResult(intent, backupRequestCode)
                            } catch (e: Exception) {
                                backupResult = null
                                backupMode = null
                                backupSourcePath = null
                                backupPassword = null
                                result.error("picker_unavailable", e.message, null)
                            }
                        }
                    }
                    "openEncryptedBackup" -> {
                        val password = call.argument<String>("password")
                        if (password.isNullOrEmpty() || password.length < 12) {
                            result.error("bad_args", "The backup password must contain at least 12 characters.", null)
                        } else if (backupResult != null) {
                            result.error("busy", "Another backup operation is active.", null)
                        } else {
                            backupResult = result
                            backupMode = "open"
                            backupPassword = password
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                            }
                            try {
                                startActivityForResult(intent, backupRequestCode)
                            } catch (e: Exception) {
                                backupResult = null
                                backupMode = null
                                backupPassword = null
                                result.error("picker_unavailable", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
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
                    "refresh" -> {
                        try {
                            sendBroadcast(
                                Intent(NoorWallpaperStore.ACTION_REFRESH).setPackage(packageName),
                            )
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
                    "activeTargets" -> {
                        try {
                            val wm = WallpaperManager.getInstance(this)
                            val mine = ComponentName(this, NoorWallpaperService::class.java)
                            // Per-screen queries are only used where Android exposes them.
                            val perScreen = Build.VERSION.SDK_INT >= 34
                            val homeInfo = if (perScreen) {
                                wm.getWallpaperInfo(WallpaperManager.FLAG_SYSTEM)
                            } else {
                                wm.wallpaperInfo
                            }
                            val lockActive: Boolean? = if (perScreen) {
                                wm.getWallpaperInfo(WallpaperManager.FLAG_LOCK)?.component == mine
                            } else {
                                null
                            }
                            result.success(
                                mapOf(
                                    "sdk" to Build.VERSION.SDK_INT,
                                    "perScreenKnown" to perScreen,
                                    "home" to (homeInfo?.component == mine),
                                    "lock" to lockActive,
                                ),
                            )
                        } catch (e: Exception) {
                            result.success(null)
                        }
                    }
                    "setLockImage" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrEmpty()) {
                            result.success(mapOf("status" to "error", "message" to "no path"))
                        } else {
                            Thread {
                                val out: Map<String, Any?> = try {
                                    if (Build.VERSION.SDK_INT < 24) {
                                        mapOf("status" to "unsupported")
                                    } else {
                                        val wm = WallpaperManager.getInstance(this)
                                        if (!wm.isWallpaperSupported || !wm.isSetWallpaperAllowed) {
                                            mapOf("status" to "unsupported")
                                        } else {
                                            val bmp = android.graphics.BitmapFactory.decodeFile(path)
                                            if (bmp == null) {
                                                mapOf("status" to "error", "message" to "decode failed")
                                            } else {
                                                wm.setBitmap(bmp, null, true, WallpaperManager.FLAG_LOCK)
                                                bmp.recycle()
                                                mapOf("status" to "accepted")
                                            }
                                        }
                                    }
                                } catch (e: Exception) {
                                    mapOf("status" to "error", "message" to (e.message ?: "unknown"))
                                }
                                runOnUiThread { result.success(out) }
                            }.start()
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
                            pendingAlarmJson = json
                            requestPermissions(
                                arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
                                4109,
                            )
                            result.success("notification_permission_required")
                        } else {
                            pendingAlarmJson = null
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
                        pendingAlarmJson = null
                        PrayerAlarmScheduler.cancel(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }


    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 4109) return
        val json = pendingAlarmJson
        pendingAlarmJson = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted && json != null) {
            try {
                PrayerAlarmScheduler.schedule(this, json)
            } catch (_: Exception) {
            }
        }
    }

    private fun friendlyBackupError(e: Throwable): String {
        var cause: Throwable? = e
        while (cause != null) {
            if (cause is javax.crypto.AEADBadTagException) {
                return "Wrong password, or the backup file is damaged."
            }
            if (cause is EOFException) {
                return "The backup file is incomplete or truncated."
            }
            cause = cause.cause
        }
        if (e is GeneralSecurityException) return "Wrong password, or the backup file is damaged."
        return e.message ?: "Backup operation failed."
    }

    private fun sha256Of(file: File): ByteArray {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                digest.update(buffer, 0, count)
            }
        }
        return digest.digest()
    }

    /** Reads the saved backup back, authenticates it, and compares it with the source. */
    private fun verifySavedBackup(source: File, password: String, uri: android.net.Uri) {
        val restored = decryptBackupFromUri(password, uri)
        try {
            check(sha256Of(restored).contentEquals(sha256Of(source))) {
                "The saved backup does not match the original."
            }
        } finally {
            restored.delete()
        }
    }

    private fun deleteQuietly(uri: android.net.Uri) {
        try {
            DocumentsContract.deleteDocument(contentResolver, uri)
        } catch (_: Exception) {
        }
    }

    private fun deriveBackupKey(password: String, salt: ByteArray): SecretKeySpec {
        val spec = PBEKeySpec(password.toCharArray(), salt, backupIterations, 256)
        return try {
            val bytes = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                .generateSecret(spec).encoded
            SecretKeySpec(bytes, "AES")
        } finally {
            spec.clearPassword()
        }
    }

    private fun encryptBackupToUri(sourcePath: String, password: String, uri: android.net.Uri) {
        val source = File(sourcePath)
        require(source.isFile && source.length() <= maxBackupBytes) { "Backup source is missing or too large." }
        val salt = ByteArray(16).also { SecureRandom().nextBytes(it) }
        val nonce = ByteArray(12).also { SecureRandom().nextBytes(it) }
        val headerBuffer = ByteArrayOutputStream()
        DataOutputStream(headerBuffer).use {
            it.write(backupMagic)
            it.writeInt(backupIterations)
            it.write(salt)
            it.write(nonce)
        }
        val header = headerBuffer.toByteArray()
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, deriveBackupKey(password, salt), GCMParameterSpec(128, nonce))
        cipher.updateAAD(header)

        val output = contentResolver.openOutputStream(uri, "w")
            ?: error("Could not open the selected backup destination.")
        output.use { raw ->
            raw.write(header)
            CipherOutputStream(raw, cipher).use { encrypted ->
                source.inputStream().use { input ->
                    input.copyTo(encrypted, 64 * 1024)
                }
            }
        }
        try {
            verifySavedBackup(source, password, uri)
        } catch (e: Exception) {
            deleteQuietly(uri)
            throw IOException("The backup could not be verified after saving, so it was deleted. " +
                (friendlyBackupError(e)), e)
        }
    }

    private fun decryptBackupFromUri(password: String, uri: android.net.Uri): File {
        val input = contentResolver.openInputStream(uri)
            ?: error("Could not open the selected backup file.")
        val temporary = File(cacheDir, "noor-restored-${System.currentTimeMillis()}.tmp")
        try {
            input.use { raw ->
                val data = DataInputStream(raw)
                val magic = ByteArray(backupMagic.size)
                data.readFully(magic)
                require(magic.contentEquals(backupMagic)) { "This is not a Noor encrypted backup." }
                val iterations = data.readInt()
                require(iterations in 100_000..1_000_000) { "Unsupported backup encryption settings." }
                val salt = ByteArray(16).also { data.readFully(it) }
                val nonce = ByteArray(12).also { data.readFully(it) }
                val headerBuffer = ByteArrayOutputStream()
                DataOutputStream(headerBuffer).use {
                    it.write(magic)
                    it.writeInt(iterations)
                    it.write(salt)
                    it.write(nonce)
                }
                val header = headerBuffer.toByteArray()
                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                val key = if (iterations == backupIterations) {
                    deriveBackupKey(password, salt)
                } else {
                    val spec = PBEKeySpec(password.toCharArray(), salt, iterations, 256)
                    try {
                        SecretKeySpec(
                            SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                                .generateSecret(spec).encoded,
                            "AES",
                        )
                    } finally {
                        spec.clearPassword()
                    }
                }
                cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, nonce))
                cipher.updateAAD(header)
                CipherInputStream(data, cipher).use { decrypted ->
                    temporary.outputStream().use { output ->
                        val buffer = ByteArray(64 * 1024)
                        var total = 0L
                        while (true) {
                            val count = decrypted.read(buffer)
                            if (count < 0) break
                            total += count
                            require(total <= maxBackupBytes) { "Decrypted backup is too large." }
                            output.write(buffer, 0, count)
                        }
                        output.flush()
                    }
                }
            }
            return temporary
        } catch (e: Exception) {
            temporary.delete()
            throw e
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
