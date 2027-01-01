package com.noor.noor

import android.app.WallpaperColors
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.wallpaper.WallpaperService
import android.view.SurfaceHolder
import org.json.JSONObject
import java.io.File
import java.security.MessageDigest
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

object NoorWallpaperStore {
    const val ACTION_REFRESH = "com.noor.noor.ACTION_REFRESH_WALLPAPER"
    const val PREFS = "noor_wallpaper"
    const val KEY = "snapshot"
    fun layerFile(context: Context): File = File(context.filesDir, "noor_ayah_layer.png")
    fun backgroundFile(context: Context): File = File(context.filesDir, "noor_background.png")
    fun generationRoot(context: Context): File = File(context.filesDir, "noor_wallpaper")
}

/** One validated wallpaper generation, fully loaded into memory. */
internal class NoorGeneration(
    val id: String,
    val snapshot: JSONObject,
    val layer: Bitmap?,
    val background: Bitmap?,
) {
    fun recycle() {
        layer?.recycle()
        background?.recycle()
    }
}

/**
 * Reads the generations written by Flutter (wallpaper_generation_store.dart).
 * A generation is used only if its manifest, file sizes and SHA-256 all match,
 * so a half-written or damaged one is never shown.
 */
internal object NoorGenerations {
    private const val SCHEMA = 1
    private const val POINTER = "active.json"
    private const val SCHEDULE = "schedule.json"
    private val ID = Regex("^g-[0-9a-z]+-[0-9a-f]+$")
    private val ALLOWED = setOf("snapshot.json", "layer.png", "background.png")

    /** Changes whenever active.json is replaced; -1 when it does not exist. */
    fun pointerStamp(root: File): Long {
        val f = File(root, POINTER)
        return if (f.exists()) f.lastModified() xor f.length() else -1L
    }

    /** active, then previous, then the newest folders on disk. */
    fun candidateIds(root: File, preferred: String? = null): List<String> {
        val out = ArrayList<String>()
        if (preferred != null && ID.matches(preferred)) out.add(preferred)
        try {
            val ptr = JSONObject(File(root, POINTER).readText())
            for (key in listOf("active", "previous")) {
                val v = ptr.optString(key, "")
                if (ID.matches(v) && !out.contains(v)) out.add(v)
            }
        } catch (e: Exception) {
            // Missing or corrupt pointer: fall through to the folder scan.
        }
        val scanned = root.listFiles()
            ?.filter { it.isDirectory && ID.matches(it.name) && !out.contains(it.name) }
            ?.sortedByDescending { it.lastModified() }
            ?.take(5)
            ?.map { it.name }
        if (scanned != null) out.addAll(scanned)
        return out
    }

    private data class ScheduledSlot(val start: Long, val id: String)

    // schedule.json is replaced atomically by Flutter. Cache its parsed slots
    // by file metadata so the minute-by-minute draw path does not repeatedly
    // read and parse the same JSON document.
    private var cachedScheduleStamp: Long = Long.MIN_VALUE
    private var cachedScheduleSlots: List<ScheduledSlot> = emptyList()

    /** The generation planned for [now] in schedule.json: the last slot that has started. */
    @Synchronized
    fun scheduledId(root: File, now: Long): String? {
        val file = File(root, SCHEDULE)
        val stamp = if (file.exists()) file.lastModified() xor file.length() else -1L
        if (stamp != cachedScheduleStamp) {
            val parsed = ArrayList<ScheduledSlot>()
            try {
                val j = JSONObject(file.readText())
                if (j.optInt("v", -1) == 1) {
                    val slots = j.optJSONArray("slots")
                    if (slots != null) {
                        for (i in 0 until slots.length()) {
                            val slot = slots.optJSONObject(i) ?: continue
                            val start = slot.optLong("s", Long.MAX_VALUE)
                            val id = slot.optString("id", "")
                            if (ID.matches(id) && start != Long.MAX_VALUE) {
                                parsed.add(ScheduledSlot(start, id))
                            }
                        }
                    }
                }
            } catch (e: Exception) {
                // Missing or corrupt schedule: cache an empty result until it changes.
            }
            cachedScheduleSlots = parsed
            cachedScheduleStamp = stamp
        }

        var best: ScheduledSlot? = null
        for (slot in cachedScheduleSlots) {
            if (slot.start <= now && (best == null || slot.start >= best.start)) {
                best = slot
            }
        }
        return best?.id
    }

    /// Explicit Flutter refreshes must invalidate this metadata cache too:
    /// rapid atomic replacements can share the same timestamp and byte length.
    @Synchronized
    fun invalidateScheduleCache() {
        cachedScheduleStamp = Long.MIN_VALUE
        cachedScheduleSlots = emptyList()
    }

    /** Changes whenever schedule.json is replaced; -1 when it does not exist. */
    fun scheduleStamp(root: File): Long {
        val f = File(root, SCHEDULE)
        return if (f.exists()) f.lastModified() xor f.length() else -1L
    }

    private fun sha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().buffered().use { input ->
            val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                digest.update(buffer, 0, count)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    fun load(root: File, id: String): NoorGeneration? {
        if (!ID.matches(id)) return null
        val dir = File(root, id)
        var layer: Bitmap? = null
        var background: Bitmap? = null
        var ok = false
        try {
            val manifest = JSONObject(File(dir, "manifest.json").readText())
            if (manifest.optInt("v", -1) != SCHEMA || manifest.optString("id", "") != id) return null
            val files = manifest.optJSONObject("files") ?: return null
            if (!files.has("snapshot.json")) return null
            var snapshot: JSONObject? = null
            val names = files.keys()
            while (names.hasNext()) {
                val name = names.next()
                if (!ALLOWED.contains(name)) return null
                val spec = files.optJSONObject(name) ?: return null
                val f = File(dir, name)
                if (!f.isFile || f.length() != spec.optLong("size", -1L)) return null
                if (sha256(f) != spec.optString("sha256", "")) return null
                when (name) {
                    "snapshot.json" -> snapshot = JSONObject(f.readText(Charsets.UTF_8))
                    "layer.png" -> layer = BitmapFactory.decodeFile(f.absolutePath) ?: return null
                    "background.png" -> background = BitmapFactory.decodeFile(f.absolutePath) ?: return null
                }
            }
            val snap = snapshot ?: return null
            ok = true
            return NoorGeneration(id, snap, layer, background)
        } catch (e: Exception) {
            return null
        } catch (e: OutOfMemoryError) {
            return null
        } finally {
            if (!ok) {
                layer?.recycle()
                background?.recycle()
            }
        }
    }
}

/**
 * Draws the background, clock, dates and prayer row. The ayah is a ready-made
 * transparent image from Flutter, so no Quranic text is ever drawn here.
 * Redraws once a minute and only while the wallpaper is visible.
 */
class NoorWallpaperService : WallpaperService() {
    private val engines = LinkedHashSet<NoorEngine>()

    override fun onCreateEngine(): Engine = NoorEngine().also(engines::add)

    override fun onConfigurationChanged(newConfig: android.content.res.Configuration) {
        super.onConfigurationChanged(newConfig)
        engines.toList().forEach { it.onHostConfigurationChanged() }
    }

    private inner class NoorEngine : Engine() {
        // Keep launcher/system surfaces neutral instead of inheriting an
        // emerald accent from the wallpaper's fallback background.
        override fun onComputeColors(): WallpaperColors {
            val primary = Color.valueOf(Color.rgb(17, 27, 42))
            val secondary = Color.valueOf(Color.rgb(29, 40, 56))
            return WallpaperColors(primary, secondary, null)
        }

        private val lockStateReceiver = object : android.content.BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: android.content.Intent?) {
                if (intent?.action == NoorWallpaperStore.ACTION_REFRESH) {
                    // A newly published generation can have the same pointer
                    // file length and filesystem timestamp as the previous
                    // one. Invalidate cached native bitmaps/generation on the
                    // explicit refresh signal instead of relying on metadata
                    // stamps alone; otherwise font-colour edits can remain
                    // invisible even though the new files were published.
                    genStamp = Long.MIN_VALUE
                    loadingStamp = Long.MIN_VALUE
                    NoorGenerations.invalidateScheduleCache()
                    layerStamp = -1L
                    backgroundStamp = -1L
                }
                draw()
                android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({ draw() }, 500)
            }
        }

        init {
            try {
                val f = android.content.IntentFilter()
                f.addAction(android.content.Intent.ACTION_USER_PRESENT)
                f.addAction(android.content.Intent.ACTION_SCREEN_ON)
                f.addAction(android.content.Intent.ACTION_SCREEN_OFF)
                f.addAction(android.content.Intent.ACTION_DATE_CHANGED)
                f.addAction(android.content.Intent.ACTION_TIME_CHANGED)
                f.addAction(android.content.Intent.ACTION_TIMEZONE_CHANGED)
                f.addAction(NoorWallpaperStore.ACTION_REFRESH)
                if (Build.VERSION.SDK_INT >= 33) {
                    this@NoorWallpaperService.registerReceiver(
                        lockStateReceiver,
                        f,
                        Context.RECEIVER_NOT_EXPORTED,
                    )
                } else {
                    this@NoorWallpaperService.registerReceiver(lockStateReceiver, f)
                }
            } catch (e: Exception) {
            }
        }

        private val handler = Handler(Looper.getMainLooper())
        // File reads, SHA-256 verification and bitmap decoding must never run
        // on the wallpaper drawing thread.
        private val generationLoader = Executors.newSingleThreadExecutor()
        private var loadingStamp = -2L
        private var visible = false
        private var destroyed = false
        private var layer: Bitmap? = null
        private var layerStamp = -1L
        private var background: Bitmap? = null
        private var backgroundStamp = -1L
        private var baseTypeface: Typeface? = null
        private var regularTypeface: Typeface? = null
        private var boldTypeface: Typeface? = null
        private val clock12Formatter = SimpleDateFormat("h:mm a", Locale.ENGLISH)
        private val clock24Formatter = SimpleDateFormat("HH:mm", Locale.ENGLISH)
        private val gregorianFormatter = SimpleDateFormat("EEEE, d MMMM yyyy", Locale.ENGLISH)
        private val dateKeyFormatter = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        private val prayer12Formatter = SimpleDateFormat("h:mm", Locale.ENGLISH)
        private val prayer24Formatter = SimpleDateFormat("HH:mm", Locale.ENGLISH)
        private val prayerOrder = listOf("fajr", "dhuhr", "asr", "maghrib", "isha")
        private val prayerNames = mapOf(
            "fajr" to "Fajr", "dhuhr" to "Dhuhr", "asr" to "Asr",
            "maghrib" to "Maghrib", "isha" to "Isha",
        )
        // adaptiveTextColor is called sequentially on the wallpaper main thread.
        // Reuse its fixed 9x11 luminance sample buffer instead of allocating per region.
        private val contrastSamples = DoubleArray(99)
        private var useCustomTextColor = false
        // Reuse drawing primitives across minute-by-minute redraws.
        private val backgroundPaint = Paint()
        private val overlayPaint = Paint()
        private val bitmapPaint = Paint(Paint.FILTER_BITMAP_FLAG)
        private val bitmapDestination = RectF()
        private val primaryTextPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val secondaryTextPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        private var backgroundShaderHeight = 0
        private var backgroundShader: LinearGradient? = null
        private var gen: NoorGeneration? = null
        private var genStamp = -2L

        private val tick = object : Runnable {
            override fun run() {
                if (!visible) return
                draw()
                scheduleNext()
            }
        }

        override fun onVisibilityChanged(visible: Boolean) {
            this.visible = visible
            handler.removeCallbacks(tick)
            if (visible) {
                draw()
                scheduleNext()
            }
        }

        override fun onSurfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
            super.onSurfaceChanged(holder, format, width, height)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                notifyColorsChanged()
            }
            draw()
        }

        fun onHostConfigurationChanged() {
            backgroundShader = null
            backgroundShaderHeight = 0
            if (visible) draw()
        }

        override fun onSurfaceDestroyed(holder: SurfaceHolder) {
            visible = false
            handler.removeCallbacks(tick)
            super.onSurfaceDestroyed(holder)
        }

        override fun onDestroy() {
            engines.remove(this)
            try {
                this@NoorWallpaperService.unregisterReceiver(lockStateReceiver)
            } catch (e: Exception) {
            }
            visible = false
            destroyed = true
            handler.removeCallbacks(tick)
            layer?.recycle()
            layer = null
            background?.recycle()
            background = null
            gen?.recycle()
            gen = null
            generationLoader.shutdownNow()
            super.onDestroy()
        }

        private fun scheduleNext() {
            val now = System.currentTimeMillis()
            handler.postDelayed(tick, 60_000L - (now % 60_000L) + 100L)
        }

        private fun draw() {
            val holder = surfaceHolder ?: return
            var canvas: Canvas? = null
            try {
                canvas = holder.lockCanvas()
                if (canvas != null) render(canvas)
            } catch (e: Exception) {
                // Never crash the home screen over a drawing problem.
            } finally {
                if (canvas != null) {
                    try {
                        holder.unlockCanvasAndPost(canvas)
                    } catch (e: Exception) {
                    }
                }
            }
        }

        private fun readSnapshot(): JSONObject? {
            // Flutter's persisted snapshot is also updated by the background
            // date-refresh task. Prefer the newest valid copy from either store.
            val flutterRaw = getSharedPreferences(
                "FlutterSharedPreferences",
                Context.MODE_PRIVATE,
            ).getString("flutter.wallpaper.live.legacy.snapshot", null)
            val flutterSnapshot = try {
                if (flutterRaw.isNullOrBlank()) null else JSONObject(flutterRaw)
            } catch (_: Exception) {
                null
            }
            val nativeRaw = getSharedPreferences(
                NoorWallpaperStore.PREFS,
                Context.MODE_PRIVATE,
            ).getString(NoorWallpaperStore.KEY, null)
            val nativeSnapshot = try {
                if (nativeRaw.isNullOrBlank()) null else JSONObject(nativeRaw)
            } catch (_: Exception) {
                null
            }
            if (flutterSnapshot == null) return nativeSnapshot
            if (nativeSnapshot == null) return flutterSnapshot
            return if (
                flutterSnapshot.optLong("generatedAt", 0L) >=
                nativeSnapshot.optLong("generatedAt", 0L)
            ) {
                flutterSnapshot
            } else {
                nativeSnapshot
            }
        }

        private fun typeface(bold: Boolean): Typeface {
            val base = baseTypeface ?: try {
                Typeface.createFromAsset(assets, "flutter_assets/assets/fonts/Manrope.ttf")
            } catch (e: Exception) {
                Typeface.DEFAULT
            }
            baseTypeface = base
            if (bold) {
                return boldTypeface ?: Typeface.create(base, Typeface.BOLD).also { boldTypeface = it }
            }
            return regularTypeface ?: Typeface.create(base, Typeface.NORMAL).also { regularTypeface = it }
        }

        /// Samples the wallpaper behind one lock-screen text region after
        /// the same darkness overlay used by onDraw. Each region chooses its
        /// own foreground so a bright centre cannot force dark text over a
        /// dark clock area (or vice versa).
        private fun adaptiveTextColor(
            bitmap: Bitmap?,
            screenWidth: Int,
            screenHeight: Int,
            centerX: Float,
            centerY: Float,
            overlay: Float,
            fallback: Int,
            halfWidthFraction: Float = 0.32f,
            halfHeightFraction: Float = 0.045f,
            custom: Boolean = useCustomTextColor,
        ): Int {
            if (custom || screenWidth <= 0 || screenHeight <= 0) return fallback
            val samples = contrastSamples
            var sampleIndex = 0
            val left = (centerX - halfWidthFraction).coerceIn(0f, 1f)
            val right = (centerX + halfWidthFraction).coerceIn(0f, 1f)
            val top = (centerY - halfHeightFraction).coerceIn(0f, 1f)
            val bottom = (centerY + halfHeightFraction).coerceIn(0f, 1f)
            val topColor = 0xFF111B2A.toInt()
            val bottomColor = 0xFF1D2838.toInt()
            val darkness = overlay.coerceIn(0f, 0.8f)

            for (row in 0..8) {
                val fy = top + (bottom - top) * row / 8f
                for (column in 0..10) {
                    val fx = left + (right - left) * column / 10f
                    val source = if (bitmap != null && !bitmap.isRecycled) {
                        val px = (fx * (bitmap.width - 1)).toInt().coerceIn(0, bitmap.width - 1)
                        val py = (fy * (bitmap.height - 1)).toInt().coerceIn(0, bitmap.height - 1)
                        bitmap.getPixel(px, py)
                    } else {
                        val red = (Color.red(topColor) * (1f - fy) + Color.red(bottomColor) * fy).toInt()
                        val green = (Color.green(topColor) * (1f - fy) + Color.green(bottomColor) * fy).toInt()
                        val blue = (Color.blue(topColor) * (1f - fy) + Color.blue(bottomColor) * fy).toInt()
                        Color.rgb(red, green, blue)
                    }
                    val visible = Color.rgb(
                        (Color.red(source) * (1f - darkness)).toInt().coerceIn(0, 255),
                        (Color.green(source) * (1f - darkness)).toInt().coerceIn(0, 255),
                        (Color.blue(source) * (1f - darkness)).toInt().coerceIn(0, 255),
                    )
                    samples[sampleIndex++] = Color.luminance(visible).toDouble()
                }
            }
            if (sampleIndex == 0) return fallback
            samples.sort()
            val low = samples[((sampleIndex - 1) * 0.25).toInt()]
            val high = samples[((sampleIndex - 1) * 0.75).toInt()]
            val dark = 0xFF171A18.toInt()
            val light = 0xFFFDFCF7.toInt()
            fun contrast(foreground: Double, background: Double): Double {
                val brighter = maxOf(foreground, background)
                val darker = minOf(foreground, background)
                return (brighter + 0.05) / (darker + 0.05)
            }
            val darkWorst = contrast(Color.luminance(dark).toDouble(), low)
            val lightWorst = contrast(Color.luminance(light).toDouble(), high)
            return if (darkWorst >= lightWorst) dark else light
        }

        private fun configureTextPaint(
            paint: Paint,
            size: Float,
            color: Int,
            align: Paint.Align,
            bold: Boolean,
            shadowOn: Boolean,
            strength: Float,
            k: Float,
        ) {
            paint.reset()
            paint.isAntiAlias = true
            paint.textSize = size
            paint.color = color
            paint.textAlign = align
            paint.typeface = typeface(bold)
            if (shadowOn) {
                val a = (strength.coerceIn(0f, 1f) * 255).toInt()
                val halo = if (Color.luminance(color) < 0.5f) Color.WHITE else Color.BLACK
                paint.setShadowLayer(
                    6f * k,
                    0f,
                    2f * k,
                    Color.argb(a, Color.red(halo), Color.green(halo), Color.blue(halo)),
                )
            }
        }

        private fun textPaint(
            size: Float, color: Int, align: Paint.Align, bold: Boolean,
            shadowOn: Boolean, strength: Float, k: Float,
        ): Paint = primaryTextPaint.also {
            configureTextPaint(it, size, color, align, bold, shadowOn, strength, k)
        }

        private fun fit(p: Paint, text: String, maxWidth: Float) {
            while (p.measureText(text) > maxWidth && p.textSize > 8f) {
                p.textSize = p.textSize - 1f
            }
        }

        private fun loadLayer(): Bitmap? {
            val f = NoorWallpaperStore.layerFile(this@NoorWallpaperService)
            if (!f.exists()) {
                layer?.recycle()
                layer = null
                layerStamp = -1L
                return null
            }
            val stamp = f.lastModified() xor f.length()
            if (layer == null || stamp != layerStamp) {
                layer?.recycle()
                layer = BitmapFactory.decodeFile(f.absolutePath)
                layerStamp = stamp
            }
            return layer
        }

        private fun loadBackground(): Bitmap? {
            val f = NoorWallpaperStore.backgroundFile(this@NoorWallpaperService)
            if (!f.exists()) {
                background?.recycle()
                background = null
                backgroundStamp = -1L
                return null
            }
            val stamp = f.lastModified() xor f.length()
            if (background == null || stamp != backgroundStamp) {
                background?.recycle()
                background = BitmapFactory.decodeFile(f.absolutePath)
                backgroundStamp = stamp
            }
            return background
        }

        /**
         * The generation to draw, or null to use the legacy files. Reloads only
         * when active.json changed. If nothing valid can be loaded, whatever is
         * already on screen keeps being drawn.
         */
        /**
         * Returns the last validated generation immediately. A changed pointer
         * triggers background verification/decode; the old bitmap stays live
         * until a complete replacement is ready.
         */
        private fun currentGeneration(): NoorGeneration? {
            val root = NoorWallpaperStore.generationRoot(this@NoorWallpaperService)
            val sched = NoorGenerations.scheduledId(root, System.currentTimeMillis())
            val stamp = NoorGenerations.pointerStamp(root) xor NoorGenerations.scheduleStamp(root) xor (sched?.hashCode()?.toLong() ?: 0L)
            if (stamp == genStamp || stamp == loadingStamp) return gen

            loadingStamp = stamp
            try {
                generationLoader.execute {
                    var found: NoorGeneration? = null
                    // A failed read/decode can be transient (for example while
                    // Flutter is publishing files). Retry on the next minute
                    // tick instead of permanently caching this schedule stamp.
                    // When a scheduled slot exists, only accept that exact
                    // generation. Falling back to active/previous here would
                    // cache the new schedule stamp against an old Ayat and
                    // prevent the scheduled generation from ever being retried.
                    val candidates = if (sched != null) {
                        listOf(sched)
                    } else {
                        NoorGenerations.candidateIds(root)
                    }
                    for (id in candidates) {
                        val candidate = NoorGenerations.load(root, id)
                        if (candidate != null) {
                            found = candidate
                            break
                        }
                    }

                    handler.post {
                        val loaded = found
                        if (destroyed) {
                            loaded?.recycle()
                            return@post
                        }
                        if (loadingStamp != stamp) {
                            loaded?.recycle()
                            return@post
                        }
                        val latestSched = NoorGenerations.scheduledId(
                            root,
                            System.currentTimeMillis(),
                        )
                        val latestStamp = NoorGenerations.pointerStamp(root) xor
                            NoorGenerations.scheduleStamp(root) xor
                            (latestSched?.hashCode()?.toLong() ?: 0L)
                        if (latestStamp != stamp) {
                            loaded?.recycle()
                            loadingStamp = -2L
                            if (visible) draw()
                            return@post
                        }
                        if (loaded != null) {
                            val old = gen
                            gen = loaded
                            genStamp = stamp
                            if (old != null && old !== loaded) old.recycle()
                        } else {
                            // Keep the current image as a safe fallback, but do
                            // not mark this stamp as loaded. The next tick must
                            // retry so a temporarily unavailable scheduled
                            // generation can still replace the stale Ayat.
                        }
                        loadingStamp = -2L
                        if (visible) draw()
                    }
                }
            } catch (_: java.util.concurrent.RejectedExecutionException) {
                loadingStamp = -2L
            }
            return gen
        }

        private fun render(canvas: Canvas) {
            val surfaceWidth = canvas.width.toFloat()
            val surfaceHeight = canvas.height.toFloat()
            if (surfaceWidth <= 0f || surfaceHeight <= 0f) return

            // A wallpaper surface can have a different aspect ratio from the
            // generated portrait design, especially on tall phones and
            // multi-page launchers. The cover transform below fills each
            // viewport while keeping the generated scene and text aligned.
            val g = currentGeneration()
            val snap = g?.snapshot ?: readSnapshot()
            val scene = if (g != null) g.background else loadBackground()
            val contentLayer = if (g != null) g.layer else loadLayer()
            // WallpaperService may allocate a multi-page surface wider than
            // the physical display. Repeat the complete design per viewport;
            // fitting one portrait image across the virtual surface would
            // leave most home-screen pages empty.
            val displayWidth = resources.displayMetrics.widthPixels
                .takeIf { it > 0 }
                ?.toFloat()
                ?: surfaceWidth
            val tileWidth = if (surfaceWidth > displayWidth * 1.1f) {
                minOf(displayWidth, surfaceWidth)
            } else {
                surfaceWidth
            }
            val designWidth = (scene?.width ?: contentLayer?.width ?: tileWidth.toInt())
                .coerceAtLeast(1)
            val designHeight = (scene?.height ?: contentLayer?.height ?: surfaceHeight.toInt())
                .coerceAtLeast(1)
            val tileCount = kotlin.math.ceil(surfaceWidth / tileWidth)
                .toInt()
                .coerceAtLeast(1)
            // A live wallpaper must cover the complete launcher viewport.
            // Contain/fit scaling leaves the source image shorter than the
            // surface on many phones, exposing the fallback green gradient as
            // visible bands at the top and bottom. Use cover scaling and crop
            // symmetrically instead; the background and transparent content
            // layer share this transform so their alignment remains exact.
            // Overscan slightly beyond the exact cover bounds. Some
            // launchers/compositors round the wallpaper surface and viewport
            // independently; an exact edge-to-edge fit can expose a thin
            // strip of the fallback gradient at the top or bottom.
            val fitScale = maxOf(
                tileWidth / designWidth.toFloat(),
                surfaceHeight / designHeight.toFloat(),
            ) * 1.04f
            val offsetX = (tileWidth - designWidth * fitScale) / 2f
            val offsetY = (surfaceHeight - designHeight * fitScale) / 2f

            // Draw the Noor gradient underneath the scene as a safe fallback
            // for missing or transparent background pixels.
            backgroundPaint.shader = LinearGradient(
                0f, 0f, 0f, surfaceHeight,
                0xFF111B2AL.toInt(),
                0xFF1D2838L.toInt(),
                Shader.TileMode.CLAMP,
            )
            canvas.drawRect(0f, 0f, surfaceWidth, surfaceHeight, backgroundPaint)

            for (tileIndex in 0 until tileCount) {
                val tileLeft = tileIndex * tileWidth
                val canvasSave = canvas.save()
                canvas.clipRect(
                    tileLeft,
                    0f,
                    minOf(tileLeft + tileWidth, surfaceWidth),
                    surfaceHeight,
                )
                canvas.translate(tileLeft + offsetX, offsetY)
                canvas.scale(fitScale, fitScale)

                val w = designWidth.toFloat()
            val h = designHeight.toFloat()
            val k = minOf(w, h) / 360f
            val now = System.currentTimeMillis()
            val date = Date(now)
            // Samsung draws its own clock on the lock screen; skip ours there so they don't overlap.
            val onLock = try {
                (this@NoorWallpaperService.getSystemService(Context.KEYGUARD_SERVICE) as android.app.KeyguardManager).isKeyguardLocked
            } catch (e: Exception) {
                false
            }
            val st = snap?.optJSONObject("settings")

            fun flag(key: String, def: Boolean): Boolean = st?.optBoolean(key, def) ?: def
            val typography = st?.optJSONObject("typography")
            fun textStyle(group: String): JSONObject? = typography?.optJSONObject(group)
            fun styleScale(group: String): Float =
                (textStyle(group)?.optDouble("scale", 1.0) ?: 1.0).toFloat().coerceIn(0.65f, 1.8f)
            fun styleColor(group: String): Int? {
                val style = textStyle(group) ?: return null
                if (!style.has("color") || style.isNull("color")) return null
                return style.optLong("color", 0L).toInt()
            }
            fun styleTypeface(group: String, defaultBold: Boolean): Typeface {
                val style = textStyle(group)
                val preset = style?.optString("preset", "system") ?: "system"
                val family = when (preset) {
                    "airy", "iphone" -> "sans-serif-light"
                    "system", "balanced", "samsung" -> "sans-serif"
                    "crisp", "pixel" -> "sans-serif-medium"
                    "condensed" -> "sans-serif-condensed"
                    "editorial", "serif" -> "serif"
                    "rounded" -> "sans-serif-rounded"
                    "mono" -> "monospace"
                    "custom" -> when (style?.optString("customFamily", "sans-serif") ?: "sans-serif") {
                        "sans-serif-light", "sans-serif-medium", "sans-serif-condensed",
                        "sans-serif-rounded", "serif", "monospace" -> style?.optString("customFamily", "sans-serif") ?: "sans-serif"
                        else -> "sans-serif"
                    }
                    else -> "sans-serif"
                }
                var flags = if (style?.optBoolean("bold", defaultBold) ?: defaultBold) Typeface.BOLD else Typeface.NORMAL
                if (style?.optBoolean("italic", false) == true) flags = flags or Typeface.ITALIC
                return Typeface.create(family, flags)
            }

            fun drawStyledText(canvas: Canvas, group: String, text: String, x: Float, y: Float, paint: Paint) {
                val spacing = ((textStyle(group)?.optDouble("letterSpacing", 0.0) ?: 0.0).toFloat() * k)
                if (spacing == 0f || text.length < 2) {
                    canvas.drawText(text, x, y, paint)
                    return
                }
                val oldAlign = paint.textAlign
                val width = paint.measureText(text) + spacing * (text.length - 1)
                val startX = when (oldAlign) {
                    Paint.Align.CENTER -> x - width / 2f
                    Paint.Align.RIGHT -> x - width
                    else -> x
                }
                paint.textAlign = Paint.Align.LEFT
                var cursor = startX
                for (character in text) {
                    val glyph = character.toString()
                    canvas.drawText(glyph, cursor, y, paint)
                    cursor += paint.measureText(glyph) + spacing
                }
                paint.textAlign = oldAlign
            }

            // Keep the live wallpaper clock in 24-hour format; never render AM/PM.
            val use24 = true
            val textColor = if (st != null && st.has("textColor")) {
                st.optLong("textColor", 0xFFF7F5EFL).toInt()
            } else {
                0xFFF7F5EFL.toInt()
            }
            useCustomTextColor = st?.optString("textColorMode", "intelligent") == "custom"
            val elementColors = st?.optJSONObject("textColors")
            fun elementColor(key: String): Int =
                elementColors?.optLong(key, textColor.toLong())?.toInt() ?: textColor
            val shadowOn = flag("shadow", true)
            val strength = (st?.optDouble("shadowStrength", 0.6) ?: 0.6).toFloat()
            val overlay = (st?.optDouble("overlayOpacity", 0.35) ?: 0.35).toFloat().coerceIn(0f, 0.8f)
            val scale = (st?.optDouble("clockScale", 1.0) ?: 1.0).toFloat().coerceIn(0.6f, 1.6f)
            val align = st?.optString("align", "center") ?: "center"
            val placement = st?.optString("clockPlacement", "top") ?: "top"
            val pAlign = when (align) {
                "start" -> Paint.Align.LEFT
                "end" -> Paint.Align.RIGHT
                else -> Paint.Align.CENTER
            }
            val x = when (align) {
                "start" -> 28f * k
                "end" -> w - 28f * k
                else -> w / 2f
            }

            // Background: neutral dark blue-grey gradient, then the darkness overlay.
            if (backgroundShader == null || backgroundShaderHeight != h.toInt()) {
                backgroundShaderHeight = h.toInt()
                backgroundShader = LinearGradient(
                    0f, 0f, 0f, h,
                    0xFF111B2AL.toInt(),
                    0xFF1D2838L.toInt(),
                    Shader.TileMode.CLAMP,
                )
            }
            backgroundPaint.shader = backgroundShader
            canvas.drawRect(0f, 0f, w, h, backgroundPaint)
            bitmapDestination.set(0f, 0f, w, h)
            var backgroundForSampling: Bitmap? = null
            if (scene != null) {
                backgroundForSampling = scene
                canvas.drawBitmap(scene, null, bitmapDestination, bitmapPaint)
            }
            if (overlay > 0f) {
                overlayPaint.color = Color.argb((overlay * 255).toInt(), 0, 0, 0)
                canvas.drawRect(0f, 0f, w, h, overlayPaint)
            }

            // The ayah layer made by Flutter (only when the snapshot carries one).
            val hasContent = snap != null &&
                (!snap.isNull("ayah") || snap.optJSONObject("content") != null)
            if (hasContent && contentLayer != null) {
                canvas.drawBitmap(contentLayer, null, bitmapDestination, bitmapPaint)
            }

            // Clock and dates.
            var y = when (placement) {
                "center" -> h * 0.26f
                "bottom" -> h * 0.76f
                else -> 120f * k
            }
            val clockColor = styleColor("clock") ?: adaptiveTextColor(
                backgroundForSampling,
                w.toInt(),
                h.toInt(),
                (x / w).coerceIn(0f, 1f),
                (y / h).coerceIn(0f, 1f),
                overlay,
                elementColor("clock"),
                custom = useCustomTextColor && flag("customColorClock", true),
            )
            val hideDup = onLock && flag("hideClockOnLock", true)
            if (flag("showClock", true) && !hideDup) {
                val text = (if (use24) clock24Formatter else clock12Formatter).format(date)
                val p = textPaint(64f * k * scale * styleScale("clock"), clockColor, pAlign, true, shadowOn, strength, k)
                p.typeface = styleTypeface("clock", false)
                fit(p, text, w - 56f * k)
                drawStyledText(canvas, "clock", text, x, y, p)
                y += 36f * k * scale
            }
            val gregorianDateColor = styleColor("dates") ?: adaptiveTextColor(
                backgroundForSampling,
                w.toInt(),
                h.toInt(),
                (x / w).coerceIn(0f, 1f),
                (y / h).coerceIn(0f, 1f),
                overlay,
                elementColor("gregorianDate"),
                custom = useCustomTextColor,
            )
            if (flag("showGregorian", true) && !hideDup) {
                val text = gregorianFormatter.format(date)
                val p = textPaint(15f * k * styleScale("dates"), gregorianDateColor, pAlign, false, shadowOn, strength, k)
                p.typeface = styleTypeface("dates", false)
                fit(p, text, w - 56f * k)
                drawStyledText(canvas, "dates", text, x, y, p)
                y += 24f * k
            }

            // Everything below depends on today's data. If the snapshot is from
            // another day, hide it rather than show a wrong date or time.
            val todayKey = dateKeyFormatter.format(date)
            val fresh = snap != null && snap.optString("dateKey") == todayKey

            val hijri = if (fresh && !hideDup && flag("showHijri", true)) snap?.optJSONObject("hijri") else null
            if (hijri != null) {
                val text = "${hijri.optInt("day")} ${hijri.optString("monthName")} ${hijri.optInt("year")} AH"
                val hijriDateColor = styleColor("dates") ?: adaptiveTextColor(
                    backgroundForSampling,
                    w.toInt(),
                    h.toInt(),
                    (x / w).coerceIn(0f, 1f),
                    (y / h).coerceIn(0f, 1f),
                    overlay,
                    elementColor("hijriDate"),
                    custom = useCustomTextColor,
                )
                val p = textPaint(15f * k * styleScale("dates"), hijriDateColor, pAlign, false, shadowOn, strength, k)
                p.typeface = styleTypeface("dates", false)
                fit(p, text, w - 56f * k)
                drawStyledText(canvas, "dates", text, x, y, p)
            }

            val prayers = if (fresh) snap?.optJSONObject("prayers") else null
            if (prayers != null && prayers.length() >= 5) {
                val order = prayerOrder
                val names = prayerNames
                var nextKey: String? = null
                var nextAt = 0L
                var nextIsTomorrow = false
                for (key in order) {
                    val t = prayers.optLong(key, 0L)
                    if (t > now) {
                        nextKey = key
                        nextAt = t
                        break
                    }
                }
                val tomorrow = snap?.optLong("tomorrowFajr", 0L) ?: 0L
                if (nextKey == null && tomorrow > now) {
                    nextKey = "fajr"
                    nextAt = tomorrow
                    nextIsTomorrow = true
                }
                val nk: String? = nextKey
                val timeFmt = if (use24) prayer24Formatter else prayer12Formatter
                val gold = 0xFFC6A66BL.toInt()
                val baseline = h * 0.84f
                val showTable = flag("showPrayerTable", true)

                if (showTable) {
                    val colW = (w - 40f * k) / 5f
                    order.forEachIndexed { i, key ->
                        val cx = 20f * k + colW * (i + 0.5f)
                        val isNext = key == nk && !nextIsTomorrow
                        val customPrayerNames = useCustomTextColor
                        val nameColor = adaptiveTextColor(
                            backgroundForSampling,
                            w.toInt(),
                            h.toInt(),
                            (cx / w).coerceIn(0f, 1f),
                            ((baseline - 22f * k) / h).coerceIn(0f, 1f),
                            overlay,
                            elementColor("prayerNames"),
                            halfWidthFraction = (colW / w * 0.42f).coerceIn(0.035f, 0.12f),
                            halfHeightFraction = 0.025f,
                            custom = customPrayerNames,
                        )
                        val timeColor = adaptiveTextColor(
                            backgroundForSampling,
                            w.toInt(),
                            h.toInt(),
                            (cx / w).coerceIn(0f, 1f),
                            (baseline / h).coerceIn(0f, 1f),
                            overlay,
                            elementColor("prayerTimes"),
                            halfWidthFraction = (colW / w * 0.42f).coerceIn(0.035f, 0.12f),
                            halfHeightFraction = 0.025f,
                            custom = useCustomTextColor,
                        )
                        val selectedPrayerColor = styleColor("prayers")
                        val labelColor = selectedPrayerColor ?: if (!customPrayerNames && isNext && Color.luminance(nameColor) > 0.5f) gold else nameColor
                        val displayedTimeColor = selectedPrayerColor ?: if (!useCustomTextColor && isNext && Color.luminance(timeColor) > 0.5f) gold else timeColor
                        val label = primaryTextPaint
                        configureTextPaint(label, 11f * k * styleScale("prayers"), labelColor, Paint.Align.CENTER, false, shadowOn, strength, k)
                        label.typeface = styleTypeface("prayers", false)
                        val time = secondaryTextPaint
                        configureTextPaint(time, 15f * k * styleScale("prayers"), displayedTimeColor, Paint.Align.CENTER, true, shadowOn, strength, k)
                        time.typeface = styleTypeface("prayers", false)
                        drawStyledText(canvas, "prayers", names[key] ?: key, cx, baseline - 22f * k, label)
                        drawStyledText(canvas, "prayers", timeFmt.format(Date(prayers.optLong(key, 0L))), cx, baseline, time)
                    }
                }
                if (flag("showNextPrayer", true) && nk != null) {
                    val mins = ((nextAt - now) / 60_000L).coerceAtLeast(0L)
                    val left = if (mins >= 60L) "${mins / 60L}h ${mins % 60L}m" else "${mins}m"
                    val text = "${names[nk] ?: nk} in $left"
                    val rowY = if (showTable) baseline - 62f * k else baseline
                    val nextColor = adaptiveTextColor(
                        backgroundForSampling,
                        w.toInt(),
                        h.toInt(),
                        0.5f,
                        (rowY / h).coerceIn(0f, 1f),
                        overlay,
                        elementColor("countdown"),
                        halfWidthFraction = 0.28f,
                        halfHeightFraction = 0.03f,
                        custom = useCustomTextColor && flag("customColorCountdown", true),
                    )
                    val chosenCountdownColor = styleColor("countdown") ?: nextColor
                    val p = textPaint(
                        16f * k * styleScale("countdown"),
                        if (styleColor("countdown") == null && !(useCustomTextColor && flag("customColorCountdown", true)) && Color.luminance(chosenCountdownColor) > 0.5f) gold else chosenCountdownColor,
                        Paint.Align.CENTER,
                        true,
                        shadowOn,
                        strength,
                        k,
                    )
                    p.typeface = styleTypeface("countdown", false)
                    drawStyledText(canvas, "countdown", text, w / 2f, rowY, p)
                }
            }
                canvas.restoreToCount(canvasSave)
            }
        }
    }
}
