package teikengstudio.xmplus

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.SweepGradient
import androidx.core.graphics.ColorUtils
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicLong
import kotlin.math.max
import kotlin.math.min

data class RenderedWidgetArt(
    val smallDisc: Bitmap,
    val mediumComposite: Bitmap,
    val largeComposite: Bitmap,
    val backdrop: Bitmap,
    val accentColor: Int,
)

/**
 * Offloads cover decoding, downsampling, Plan-2 sleeve + half-drawn vinyl platter
 * compositing and frosted backdrop synthesis to a single background thread with
 * strict <= 380KB RemoteViews bitmap memory budget.
 */
object VinylWidgetRenderer {
    private val executor = Executors.newSingleThreadExecutor()
    private val latestVersion = AtomicLong(0L)
    private const val MAX_CACHE_FILES = 5

    fun renderAsync(
        context: Context,
        coverPath: String?,
        darkMode: Boolean,
        onComplete: (RenderedWidgetArt) -> Unit,
    ) {
        val version = latestVersion.incrementAndGet()
        val appContext = context.applicationContext
        executor.execute {
            if (latestVersion.get() != version) return@execute
            val rendered = renderSync(appContext, coverPath, darkMode)
            if (latestVersion.get() != version) return@execute
            onComplete(rendered)
        }
    }

    fun clearCache(context: Context) {
        executor.execute {
            val dir = File(context.cacheDir, "widget_art")
            if (dir.exists()) {
                dir.listFiles()?.forEach { it.delete() }
            }
        }
    }

    private fun renderSync(
        context: Context,
        coverPath: String?,
        darkMode: Boolean,
    ): RenderedWidgetArt {
        val cacheDir = File(context.cacheDir, "widget_art").apply {
            if (!exists()) mkdirs()
        }
        val coverSource = decodeBoundedCover(coverPath, 240)
        val accent = extractAccent(coverSource, darkMode)
        val keyBase = coverKey(coverPath, darkMode)

        val smallDisc = loadOrBuild(cacheDir, "v2s_$keyBase") {
            buildVinylDisc(168, coverSource, accent, darkMode)
        }
        val mediumComposite = loadOrBuild(cacheDir, "v2m_$keyBase") {
            buildSleeveVinylComposite(196, 128, coverSource, accent, darkMode)
        }
        val largeComposite = loadOrBuild(cacheDir, "v2l_$keyBase") {
            buildSleeveVinylComposite(240, 156, coverSource, accent, darkMode)
        }
        val backdrop = buildBackdrop(accent, darkMode)
        coverSource?.recycle()
        trimCache(cacheDir)
        return RenderedWidgetArt(
            smallDisc = smallDisc,
            mediumComposite = mediumComposite,
            largeComposite = largeComposite,
            backdrop = backdrop,
            accentColor = accent,
        )
    }

    private fun coverKey(coverPath: String?, darkMode: Boolean): String {
        val file = coverPath?.takeIf { it.isNotBlank() }?.let { File(it) }
        val sig = if (file != null && file.isFile) {
            "v2:${file.absolutePath}:${file.lastModified()}:${file.length()}:$darkMode"
        } else {
            "v2:none:$darkMode"
        }
        val digest = MessageDigest.getInstance("SHA-256").digest(sig.toByteArray())
        return digest.take(8).joinToString("") { "%02x".format(it) }
    }

    private inline fun loadOrBuild(
        cacheDir: File,
        key: String,
        builder: () -> Bitmap,
    ): Bitmap {
        val file = File(cacheDir, "$key.png")
        if (file.isFile) {
            BitmapFactory.decodeFile(file.absolutePath)?.let {
                file.setLastModified(System.currentTimeMillis())
                return it
            }
        }
        val built = builder()
        try {
            FileOutputStream(file).use { out ->
                built.compress(Bitmap.CompressFormat.PNG, 92, out)
            }
        } catch (_: Exception) {
            // Non-fatal disk cache failure
        }
        return built
    }

    private fun trimCache(cacheDir: File) {
        val files = cacheDir.listFiles()?.sortedByDescending { it.lastModified() } ?: return
        if (files.size <= MAX_CACHE_FILES * 3) return
        files.drop(MAX_CACHE_FILES * 3).forEach { it.delete() }
    }

    private fun decodeBoundedCover(coverPath: String?, targetPx: Int): Bitmap? {
        if (coverPath.isNullOrBlank()) return null
        val file = File(coverPath)
        if (!file.isFile || !file.canRead()) return null
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            val w = bounds.outWidth
            val h = bounds.outHeight
            if (w <= 0 || h <= 0) return null
            var sample = 1
            while ((w / sample) > targetPx * 2 && (h / sample) > targetPx * 2) {
                sample *= 2
            }
            val opts = BitmapFactory.Options().apply {
                inSampleSize = sample
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            BitmapFactory.decodeFile(file.absolutePath, opts)
        } catch (_: Exception) {
            null
        }
    }

    private fun extractAccent(cover: Bitmap?, darkMode: Boolean): Int {
        if (cover == null) {
            return if (darkMode) Color.parseColor("#77D5C7") else Color.parseColor("#08766C")
        }
        val w = cover.width
        val h = cover.height
        var rSum = 0L
        var gSum = 0L
        var bSum = 0L
        var count = 0L
        val stepX = max(1, w / 16)
        val stepY = max(1, h / 16)
        var y = 0
        while (y < h) {
            var x = 0
            while (x < w) {
                val px = cover.getPixel(x, y)
                if (Color.alpha(px) >= 128) {
                    rSum += Color.red(px)
                    gSum += Color.green(px)
                    bSum += Color.blue(px)
                    count++
                }
                x += stepX
            }
            y += stepY
        }
        if (count == 0L) {
            return if (darkMode) Color.parseColor("#77D5C7") else Color.parseColor("#08766C")
        }
        val base = Color.rgb((rSum / count).toInt(), (gSum / count).toInt(), (bSum / count).toInt())
        val hsl = FloatArray(3)
        ColorUtils.colorToHSL(base, hsl)
        hsl[1] = hsl[1].coerceIn(0.32f, 0.76f)
        hsl[2] = if (darkMode) hsl[2].coerceIn(0.50f, 0.68f) else hsl[2].coerceIn(0.34f, 0.50f)
        return ColorUtils.HSLToColor(hsl)
    }

    private fun drawHighResDisc(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        radius: Float,
        cover: Bitmap?,
        accent: Int,
        darkMode: Boolean,
    ) {
        // Subtle tinted-wax blend so record matches the album sleeve mood like MD Vinyl
        val waxMid = ColorUtils.blendARGB(Color.parseColor("#1D2026"), accent, if (darkMode) 0.42f else 0.52f)
        val waxDeep = ColorUtils.blendARGB(Color.parseColor("#101216"), accent, if (darkMode) 0.28f else 0.36f)

        // Contact drop shadow
        canvas.drawCircle(
            cx + radius * 0.03f,
            cy + radius * 0.05f,
            radius * 0.99f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(if (darkMode) 115 else 52, 0, 0, 0)
            },
        )

        // Disc body gradient
        canvas.drawCircle(
            cx,
            cy,
            radius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = RadialGradient(
                    cx,
                    cy,
                    radius,
                    intArrayOf(waxDeep, waxMid, waxDeep, ColorUtils.blendARGB(waxMid, Color.WHITE, 0.14f)),
                    floatArrayOf(0.0f, 0.55f, 0.91f, 1.0f),
                    Shader.TileMode.CLAMP,
                )
            },
        )

        // Dense micro-grooves
        val groovePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = max(0.6f, radius / 90f)
        }
        val innerR = radius * 0.44f
        val outerR = radius * 0.94f
        val count = 20
        for (i in 0..count) {
            val r = innerR + (outerR - innerR) * (i / count.toFloat())
            groovePaint.color = if (i % 4 == 0) {
                Color.argb(30, 255, 255, 255)
            } else {
                Color.argb(60, 0, 0, 0)
            }
            canvas.drawCircle(cx, cy, r, groovePaint)
        }

        // Anisotropic dual-lobe specular sheen
        val sheenMatrix = Matrix().apply { postRotate(-42f, cx, cy) }
        val sheenShader = SweepGradient(
            cx,
            cy,
            intArrayOf(
                Color.argb(0, 255, 255, 255),
                Color.argb(56, 255, 255, 255),
                Color.argb(0, 255, 255, 255),
                Color.argb(46, 255, 255, 255),
                Color.argb(0, 255, 255, 255),
            ),
            floatArrayOf(0.0f, 0.14f, 0.30f, 0.64f, 0.85f),
        ).apply { setLocalMatrix(sheenMatrix) }
        canvas.drawCircle(
            cx,
            cy,
            radius * 0.96f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { shader = sheenShader },
        )

        // Crisp center record label
        val labelRadius = radius * 0.385f
        if (cover != null) {
            val shader = BitmapShader(cover, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
            val matrix = Matrix()
            val scale = (labelRadius * 2f) / min(cover.width, cover.height).toFloat()
            matrix.setScale(scale, scale)
            matrix.postTranslate(cx - cover.width * scale * 0.5f, cy - cover.height * scale * 0.5f)
            shader.setLocalMatrix(matrix)
            canvas.drawCircle(
                cx,
                cy,
                labelRadius,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { this.shader = shader },
            )
        } else {
            canvas.drawCircle(
                cx,
                cy,
                labelRadius,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = if (darkMode) Color.parseColor("#23272F") else Color.parseColor("#F5F4F0")
                },
            )
        }

        // Label ring + center spindle hole
        canvas.drawCircle(
            cx,
            cy,
            labelRadius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = max(0.8f, radius / 110f)
                color = Color.argb(95, 255, 255, 255)
            },
        )
        val capR = max(3.5f, radius * 0.065f)
        canvas.drawCircle(
            cx,
            cy,
            capR,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (darkMode) Color.parseColor("#14171D") else Color.parseColor("#E1E4E8")
            },
        )
    }

    private fun buildVinylDisc(
        size: Int,
        cover: Bitmap?,
        accent: Int,
        darkMode: Boolean,
    ): Bitmap {
        val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        drawHighResDisc(
            canvas = canvas,
            cx = size * 0.5f,
            cy = size * 0.5f,
            radius = size * 0.46f,
            cover = cover,
            accent = accent,
            darkMode = darkMode,
        )
        return out
    }

    /**
     * Synthesizes Plan 2 physical album sleeve + half-drawn vinyl disc composite
     * for 4x2 and 4x4 widgets.
     */
    private fun buildSleeveVinylComposite(
        width: Int,
        height: Int,
        cover: Bitmap?,
        accent: Int,
        darkMode: Boolean,
    ): Bitmap {
        val out = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)

        val padY = height * 0.06f
        val sleeveSize = height - padY * 2.2f
        val sleeveLeft = width * 0.03f
        val sleeveTop = padY

        val discRadius = (sleeveSize * 0.94f) * 0.5f
        val discCx = sleeveLeft + sleeveSize + discRadius * 0.44f
        val discCy = sleeveTop + sleeveSize * 0.5f

        // 1. Half-drawn disc on the right
        drawHighResDisc(
            canvas = canvas,
            cx = discCx,
            cy = discCy,
            radius = discRadius,
            cover = cover,
            accent = accent,
            darkMode = darkMode,
        )

        // 2. Sleeve contact shadow onto disc & background
        val cornerR = max(4f, sleeveSize * 0.045f)
        val sleeveRect = RectF(sleeveLeft, sleeveTop, sleeveLeft + sleeveSize, sleeveTop + sleeveSize)
        canvas.drawRoundRect(
            RectF(sleeveRect.left + 2f, sleeveRect.top + 3.5f, sleeveRect.right + 4.5f, sleeveRect.bottom + 4.5f),
            cornerR,
            cornerR,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(if (darkMode) 135 else 68, 0, 0, 0)
            },
        )

        // 3. Album cover clipped to rounded cardboard sleeve
        val save = canvas.save()
        val clipPath = android.graphics.Path().apply {
            addRoundRect(sleeveRect, cornerR, cornerR, android.graphics.Path.Direction.CW)
        }
        canvas.clipPath(clipPath)
        if (cover != null) {
            val shader = BitmapShader(cover, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
            val matrix = Matrix()
            val scale = max(sleeveSize / cover.width.toFloat(), sleeveSize / cover.height.toFloat())
            val dx = sleeveRect.centerX() - cover.width * scale * 0.5f
            val dy = sleeveRect.centerY() - cover.height * scale * 0.5f
            matrix.setScale(scale, scale)
            matrix.postTranslate(dx, dy)
            shader.setLocalMatrix(matrix)
            canvas.drawRect(sleeveRect, Paint(Paint.ANTI_ALIAS_FLAG).apply { this.shader = shader })
        } else {
            canvas.drawRect(
                sleeveRect,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    shader = LinearGradient(
                        sleeveRect.left,
                        sleeveRect.top,
                        sleeveRect.right,
                        sleeveRect.bottom,
                        ColorUtils.blendARGB(accent, Color.WHITE, 0.16f),
                        ColorUtils.blendARGB(accent, Color.BLACK, 0.35f),
                        Shader.TileMode.CLAMP,
                    )
                },
            )
        }
        // Subtle left spine crease + delicate paper border highlight
        val spineX = sleeveRect.left + sleeveSize * 0.032f
        canvas.drawLine(
            spineX,
            sleeveRect.top,
            spineX,
            sleeveRect.bottom,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                strokeWidth = max(1f, sleeveSize * 0.012f)
                color = Color.argb(46, 0, 0, 0)
            },
        )
        canvas.drawLine(
            sleeveRect.left,
            sleeveRect.top + 0.5f,
            sleeveRect.right,
            sleeveRect.top + 0.5f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                strokeWidth = 1.2f
                color = Color.argb(72, 255, 255, 255)
            },
        )
        canvas.restoreToCount(save)

        return out
    }

    private fun buildBackdrop(accent: Int, darkMode: Boolean): Bitmap {
        val w = 64
        val h = 64
        val out = Bitmap.createBitmap(w, h, Bitmap.Config.RGB_565)
        val canvas = Canvas(out)
        val c1 = if (darkMode) {
            ColorUtils.blendARGB(Color.parseColor("#151920"), accent, 0.22f)
        } else {
            ColorUtils.blendARGB(Color.parseColor("#F5F6F8"), accent, 0.12f)
        }
        val c2 = if (darkMode) {
            ColorUtils.blendARGB(Color.parseColor("#0B0E13"), accent, 0.10f)
        } else {
            ColorUtils.blendARGB(Color.parseColor("#E6EAEF"), accent, 0.07f)
        }
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f,
                0f,
                w.toFloat(),
                h.toFloat(),
                c1,
                c2,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), paint)
        return out
    }
}
