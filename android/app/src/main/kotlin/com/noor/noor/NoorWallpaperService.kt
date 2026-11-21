package com.noor.noor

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
import android.os.Handler
import android.os.Looper
import android.service.wallpaper.WallpaperService
import android.view.SurfaceHolder
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object NoorWallpaperStore {
    const val PREFS = "noor_wallpaper"
    const val KEY = "snapshot"
    fun layerFile(context: Context): File = File(context.filesDir, "noor_ayah_layer.png")
    fun backgroundFile(context: Context): File = File(context.filesDir, "noor_background.png")
}

/**
 * Draws the background, clock, dates and prayer row. The ayah is a ready-made
 * transparent image from Flutter, so no Quranic text is ever drawn here.
 * Redraws once a minute and only while the wallpaper is visible.
 */
class NoorWallpaperService : WallpaperService() {
    override fun onCreateEngine(): Engine = NoorEngine()

    private inner class NoorEngine : Engine() {
        private val handler = Handler(Looper.getMainLooper())
        private var visible = false
        private var layer: Bitmap? = null
        private var layerStamp = -1L
        private var background: Bitmap? = null
        private var backgroundStamp = -1L
        private var baseTypeface: Typeface? = null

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
            draw()
        }

        override fun onSurfaceDestroyed(holder: SurfaceHolder) {
            visible = false
            handler.removeCallbacks(tick)
            super.onSurfaceDestroyed(holder)
        }

        override fun onDestroy() {
            visible = false
            handler.removeCallbacks(tick)
            layer?.recycle()
            layer = null
            background?.recycle()
            background = null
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
            val raw = getSharedPreferences(NoorWallpaperStore.PREFS, Context.MODE_PRIVATE)
                .getString(NoorWallpaperStore.KEY, null) ?: return null
            return try {
                JSONObject(raw)
            } catch (e: Exception) {
                null
            }
        }

        private fun typeface(bold: Boolean): Typeface {
            val base = baseTypeface ?: try {
                Typeface.createFromAsset(assets, "flutter_assets/assets/fonts/Manrope.ttf")
            } catch (e: Exception) {
                Typeface.DEFAULT
            }
            baseTypeface = base
            return Typeface.create(base, if (bold) Typeface.BOLD else Typeface.NORMAL)
        }

        private fun textPaint(
            size: Float, color: Int, align: Paint.Align, bold: Boolean,
            shadowOn: Boolean, strength: Float, k: Float,
        ): Paint {
            val p = Paint(Paint.ANTI_ALIAS_FLAG)
            p.textSize = size
            p.color = color
            p.textAlign = align
            p.typeface = typeface(bold)
            if (shadowOn) {
                val a = (strength.coerceIn(0f, 1f) * 255).toInt()
                p.setShadowLayer(6f * k, 0f, 2f * k, Color.argb(a, 0, 0, 0))
            }
            return p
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

        private fun render(canvas: Canvas) {
            val w = canvas.width.toFloat()
            val h = canvas.height.toFloat()
            val k = minOf(w, h) / 360f
            val now = System.currentTimeMillis()
            val date = Date(now)
            val snap = readSnapshot()
            val st = snap?.optJSONObject("settings")

            fun flag(key: String, def: Boolean): Boolean = st?.optBoolean(key, def) ?: def

            val use24 = flag("clock24h", false)
            val textColor = if (st != null && st.has("textColor")) {
                st.optLong("textColor", 0xFFF7F5EFL).toInt()
            } else {
                0xFFF7F5EFL.toInt()
            }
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

            // Background: brand dark green gradient, then the darkness overlay.
            val bg = Paint()
            bg.shader = LinearGradient(
                0f, 0f, 0f, h, 0xFF092D2DL.toInt(), 0xFF125352L.toInt(), Shader.TileMode.CLAMP,
            )
            canvas.drawRect(0f, 0f, w, h, bg)
            if (h >= w) {
                val scene = loadBackground()
                if (scene != null) {
                    canvas.drawBitmap(scene, null, RectF(0f, 0f, w, h), Paint(Paint.FILTER_BITMAP_FLAG))
                }
            }
            if (overlay > 0f) {
                val o = Paint()
                o.color = Color.argb((overlay * 255).toInt(), 0, 0, 0)
                canvas.drawRect(0f, 0f, w, h, o)
            }

            // The ayah layer made by Flutter (only when the snapshot carries one).
            if (h >= w && snap != null && !snap.isNull("ayah")) {
                val bmp = loadLayer()
                if (bmp != null) {
                    canvas.drawBitmap(bmp, null, RectF(0f, 0f, w, h), Paint(Paint.FILTER_BITMAP_FLAG))
                }
            }

            // Clock and dates.
            var y = when (placement) {
                "center" -> h * 0.26f
                "bottom" -> h * 0.76f
                else -> 120f * k
            }
            if (flag("showClock", true)) {
                val text = SimpleDateFormat(if (use24) "HH:mm" else "h:mm a", Locale.ENGLISH).format(date)
                val p = textPaint(64f * k * scale, textColor, pAlign, true, shadowOn, strength, k)
                fit(p, text, w - 56f * k)
                canvas.drawText(text, x, y, p)
                y += 36f * k * scale
            }
            if (flag("showGregorian", true)) {
                val text = SimpleDateFormat("EEEE, d MMMM yyyy", Locale.ENGLISH).format(date)
                val p = textPaint(15f * k, textColor, pAlign, false, shadowOn, strength, k)
                fit(p, text, w - 56f * k)
                canvas.drawText(text, x, y, p)
                y += 24f * k
            }

            // Everything below depends on today's data. If the snapshot is from
            // another day, hide it rather than show a wrong date or time.
            val todayKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(date)
            val fresh = snap != null && snap.optString("dateKey") == todayKey

            val hijri = if (fresh && flag("showHijri", true)) snap?.optJSONObject("hijri") else null
            if (hijri != null) {
                val text = "${hijri.optInt("day")} ${hijri.optString("monthName")} ${hijri.optInt("year")} AH"
                val p = textPaint(15f * k, textColor, pAlign, false, shadowOn, strength, k)
                fit(p, text, w - 56f * k)
                canvas.drawText(text, x, y, p)
            }

            val prayers = if (fresh) snap?.optJSONObject("prayers") else null
            if (prayers != null && prayers.length() >= 5) {
                val order = listOf("fajr", "dhuhr", "asr", "maghrib", "isha")
                val names = mapOf(
                    "fajr" to "Fajr", "dhuhr" to "Dhuhr", "asr" to "Asr",
                    "maghrib" to "Maghrib", "isha" to "Isha",
                )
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
                val timeFmt = SimpleDateFormat(if (use24) "HH:mm" else "h:mm", Locale.ENGLISH)
                val gold = 0xFFC6A66BL.toInt()
                val baseline = h * 0.84f
                val showTable = flag("showPrayerTable", true)

                if (showTable) {
                    val colW = (w - 40f * k) / 5f
                    order.forEachIndexed { i, key ->
                        val cx = 20f * k + colW * (i + 0.5f)
                        val isNext = key == nk && !nextIsTomorrow
                        val c = if (isNext) gold else textColor
                        val label = textPaint(11f * k, c, Paint.Align.CENTER, false, shadowOn, strength, k)
                        val time = textPaint(15f * k, c, Paint.Align.CENTER, true, shadowOn, strength, k)
                        canvas.drawText(names[key] ?: key, cx, baseline - 22f * k, label)
                        canvas.drawText(timeFmt.format(Date(prayers.optLong(key, 0L))), cx, baseline, time)
                    }
                }
                if (flag("showNextPrayer", true) && nk != null) {
                    val mins = ((nextAt - now) / 60_000L).coerceAtLeast(0L)
                    val left = if (mins >= 60L) "${mins / 60L}h ${mins % 60L}m" else "${mins}m"
                    val text = "${names[nk] ?: nk} in $left"
                    val rowY = if (showTable) baseline - 62f * k else baseline
                    val p = textPaint(16f * k, gold, Paint.Align.CENTER, true, shadowOn, strength, k)
                    canvas.drawText(text, w / 2f, rowY, p)
                }
            }
        }
    }
}
