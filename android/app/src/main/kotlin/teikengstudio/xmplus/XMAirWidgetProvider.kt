package teikengstudio.xmplus

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.view.KeyEvent
import android.view.View
import android.widget.RemoteViews
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

abstract class XMAirWidgetProvider : AppWidgetProvider() {
    protected abstract val layoutId: Int

    override fun onUpdate(
        context: Context,
        manager: AppWidgetManager,
        widgetIds: IntArray,
    ) {
        ensureScreenReceiver(context.applicationContext)
        renderAll(context.applicationContext, forceFull = true)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        ensureScreenReceiver(context.applicationContext)
        renderAll(context.applicationContext, forceFull = true)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        if (!hasAnyWidgets(context)) {
            VinylWidgetRenderer.clearCache(context.applicationContext)
            unregisterScreenReceiver(context.applicationContext)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        renderAll(context.applicationContext, forceFull = true)
    }

    companion object {
        private const val PREFS = "xmair_widget"
        private const val ACTION_MEDIA_BUTTON = "android.intent.action.MEDIA_BUTTON"
        private const val MEDIA_BUTTON_RECEIVER =
            "com.ryanheise.audioservice.MediaButtonReceiver"
        private const val ACTION_OPEN_HOME = "teikengstudio.xmplus.ACTION_OPEN_HOME"
        private const val ACTION_OPEN_VINYL = "teikengstudio.xmplus.ACTION_OPEN_VINYL"
        private const val ACTION_WIDGET_CTRL_PREFIX = "teikengstudio.xmplus.ACTION_WIDGET_"

        @Volatile
        var serviceActive: Boolean = false

        @Volatile
        private var pendingRender: Boolean = false

        @Volatile
        private var screenReceiver: BroadcastReceiver? = null

        private val mainHandler = Handler(Looper.getMainLooper())

        fun handleMethodCall(
            context: Context,
            call: MethodCall,
            result: MethodChannel.Result,
        ) {
            try {
                when (call.method) {
                    "update" -> {
                        updatePlayback(
                            context = context.applicationContext,
                            title = call.argument<String>("title").orEmpty(),
                            artist = call.argument<String>("artist").orEmpty(),
                            album = call.argument<String>("album").orEmpty(),
                            episodeLabel = call.argument<String>("episodeLabel").orEmpty(),
                            playing = call.argument<Boolean>("playing") ?: false,
                            active = call.argument<Boolean>("serviceActive") ?: false,
                            metadataChanged = call.argument<Boolean>("metadataChanged") ?: true,
                            position = call.argument<Number>("position")?.toInt() ?: 0,
                            duration = call.argument<Number>("duration")?.toInt() ?: 0,
                            coverPath = call.argument<String>("coverPath"),
                        )
                        result.success(null)
                    }
                    "setServiceActive" -> {
                        val active = call.argument<Boolean>("serviceActive") ?: false
                        serviceActive = active
                        if (!active) {
                            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                                .putBoolean("playing", false)
                                .apply()
                        }
                        if (hasAnyWidgets(context)) {
                            renderAll(context.applicationContext, forceFull = true)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                result.error("widget_update", error.message, null)
            }
        }

        fun resetStalePlayingOnProcessStart(context: Context) {
            serviceActive = false
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            if (prefs.getBoolean("playing", false)) {
                prefs.edit().putBoolean("playing", false).apply()
                if (hasAnyWidgets(context)) {
                    renderAll(context.applicationContext, forceFull = true)
                }
            }
        }

        private fun hasAnyWidgets(context: Context): Boolean {
            val manager = AppWidgetManager.getInstance(context)
            return manager.getAppWidgetIds(ComponentName(context, SmallPlayerWidgetProvider::class.java)).isNotEmpty() ||
                manager.getAppWidgetIds(ComponentName(context, MediumPlayerWidgetProvider::class.java)).isNotEmpty() ||
                manager.getAppWidgetIds(ComponentName(context, LargePlayerWidgetProvider::class.java)).isNotEmpty()
        }

        private fun isScreenInteractive(context: Context): Boolean {
            val pm = context.getSystemService(PowerManager::class.java) ?: return true
            return pm.isInteractive
        }

        @Synchronized
        private fun ensureScreenReceiver(context: Context) {
            if (screenReceiver != null) return
            val receiver = object : BroadcastReceiver() {
                override fun onReceive(ctx: Context, intent: Intent?) {
                    val action = intent?.action ?: return
                    if (action == Intent.ACTION_SCREEN_ON || action == Intent.ACTION_USER_PRESENT) {
                        val appCtx = ctx.applicationContext
                        val playing = appCtx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                            .getBoolean("playing", false)
                        if (pendingRender || playing) {
                            pendingRender = false
                            renderAll(appCtx, forceFull = true)
                        }
                    }
                }
            }
            val filter = IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_USER_PRESENT)
            }
            context.registerReceiver(receiver, filter)
            screenReceiver = receiver
        }

        @Synchronized
        private fun unregisterScreenReceiver(context: Context) {
            val receiver = screenReceiver ?: return
            try {
                context.unregisterReceiver(receiver)
            } catch (_: Exception) {
                // Ignore if already unregistered
            }
            screenReceiver = null
        }

        private fun isHotServiceReady(): Boolean {
            return serviceActive &&
                FlutterEngineCache.getInstance().get(AudioServicePlugin.getFlutterEngineId()) != null
        }

        fun updatePlayback(
            context: Context,
            title: String,
            artist: String,
            album: String = "",
            episodeLabel: String = "",
            playing: Boolean,
            active: Boolean = false,
            metadataChanged: Boolean = true,
            position: Int,
            duration: Int,
            coverPath: String?,
        ) {
            serviceActive = active
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString("title", title)
                .putString("artist", artist)
                .putString("album", album)
                .putString("episodeLabel", episodeLabel)
                .putBoolean("playing", playing)
                .putInt("position", position.coerceAtLeast(0))
                .putInt("duration", duration.coerceAtLeast(0))
                .putString("coverPath", coverPath)
                .apply()

            if (!hasAnyWidgets(context)) return
            ensureScreenReceiver(context.applicationContext)

            if (!isScreenInteractive(context)) {
                if (metadataChanged) pendingRender = true
                return
            }

            if (metadataChanged) {
                renderAll(context.applicationContext, forceFull = true)
            } else {
                renderProgressOnly(context.applicationContext)
            }
        }

        private fun renderProgressOnly(context: Context) {
            val state = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val position = state.getInt("position", 0)
            val duration = state.getInt("duration", 0)
            val manager = AppWidgetManager.getInstance(context)

            for ((provider, layout) in listOf(
                MediumPlayerWidgetProvider::class.java to R.layout.widget_xmair_medium,
                LargePlayerWidgetProvider::class.java to R.layout.widget_xmair_large,
            )) {
                val ids = manager.getAppWidgetIds(ComponentName(context, provider))
                if (ids.isEmpty()) continue
                ids.forEach { id ->
                    val partial = RemoteViews(context.packageName, layout).apply {
                        setProgressBar(
                            R.id.widget_progress,
                            1000,
                            if (duration > 0) ((position * 1000L) / duration).toInt().coerceIn(0, 1000) else 0,
                            false,
                        )
                        if (layout == R.layout.widget_xmair_large) {
                            setTextViewText(R.id.widget_time, formatProgressText(position, duration))
                        }
                    }
                    manager.partiallyUpdateAppWidget(id, partial)
                }
            }
        }

        private fun renderAll(context: Context, forceFull: Boolean) {
            if (!hasAnyWidgets(context)) return
            val state = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val coverPath = state.getString("coverPath", null)
            val nightModeFlags = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
            val darkMode = nightModeFlags == Configuration.UI_MODE_NIGHT_YES

            VinylWidgetRenderer.renderAsync(context, coverPath, darkMode) { art ->
                mainHandler.post {
                    applyRenderedWidgets(context, art)
                }
            }
        }

        private fun applyRenderedWidgets(context: Context, art: RenderedWidgetArt) {
            val manager = AppWidgetManager.getInstance(context)
            val state = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val title = state.getString("title", "").orEmpty().ifBlank { "开始收听" }
            val artist = state.getString("artist", "").orEmpty()
            val album = state.getString("album", "").orEmpty()
            val episodeLabel = state.getString("episodeLabel", "").orEmpty()
            val subtitle = listOf(album, episodeLabel, artist)
                .firstOrNull { it.isNotBlank() }
                ?.let {
                    if (album.isNotBlank() && episodeLabel.isNotBlank()) "$album · $episodeLabel" else it
                } ?: "XMAir"
            val playing = state.getBoolean("playing", false)
            val position = state.getInt("position", 0)
            val duration = state.getInt("duration", 0)
            val hot = isHotServiceReady()

            renderSize(
                context = context,
                manager = manager,
                provider = SmallPlayerWidgetProvider::class.java,
                layoutId = R.layout.widget_xmair_small,
                discBitmap = art.smallDisc,
                backdropBitmap = art.backdrop,
                accentColor = art.accentColor,
                title = title,
                subtitle = subtitle,
                playing = playing,
                position = position,
                duration = duration,
                hot = hot,
            )
            renderSize(
                context = context,
                manager = manager,
                provider = MediumPlayerWidgetProvider::class.java,
                layoutId = R.layout.widget_xmair_medium,
                discBitmap = art.mediumComposite,
                backdropBitmap = art.backdrop,
                accentColor = art.accentColor,
                title = title,
                subtitle = subtitle,
                playing = playing,
                position = position,
                duration = duration,
                hot = hot,
            )
            renderSize(
                context = context,
                manager = manager,
                provider = LargePlayerWidgetProvider::class.java,
                layoutId = R.layout.widget_xmair_large,
                discBitmap = art.largeComposite,
                backdropBitmap = art.backdrop,
                accentColor = art.accentColor,
                title = title,
                subtitle = subtitle,
                playing = playing,
                position = position,
                duration = duration,
                hot = hot,
            )
        }

        private fun renderSize(
            context: Context,
            manager: AppWidgetManager,
            provider: Class<*>,
            layoutId: Int,
            discBitmap: android.graphics.Bitmap,
            backdropBitmap: android.graphics.Bitmap,
            accentColor: Int,
            title: String,
            subtitle: String,
            playing: Boolean,
            position: Int,
            duration: Int,
            hot: Boolean,
        ) {
            val ids = manager.getAppWidgetIds(ComponentName(context, provider))
            if (ids.isEmpty()) return

            ids.forEach { id ->
                val options = manager.getAppWidgetOptions(id)
                val minWidthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250)

                val views = RemoteViews(context.packageName, layoutId).apply {
                    setImageViewBitmap(R.id.widget_backdrop, backdropBitmap)
                    setImageViewBitmap(R.id.widget_cover, discBitmap)
                    setTextViewText(R.id.widget_title, title)
                    setViewVisibility(
                        R.id.widget_vinyl_spin,
                        if (playing) View.VISIBLE else View.GONE,
                    )
                    setViewVisibility(
                        R.id.widget_vinyl_static,
                        if (playing) View.GONE else View.VISIBLE,
                    )
                    setImageViewResource(
                        R.id.widget_tonearm,
                        if (playing) R.drawable.ic_vinyl_tonearm_playing
                        else R.drawable.ic_vinyl_tonearm_paused,
                    )
                    setImageViewResource(
                        R.id.widget_play,
                        if (playing) R.drawable.ic_widget_pause
                        else R.drawable.ic_widget_play,
                    )
                    setInt(R.id.widget_play, "setColorFilter", accentColor)

                    setOnClickPendingIntent(R.id.widget_root, openAppIntent(context, immersive = false))
                    setOnClickPendingIntent(R.id.widget_cover, openAppIntent(context, immersive = true))
                    if (layoutId == R.layout.widget_xmair_large) {
                        setOnClickPendingIntent(R.id.widget_immersive_btn, openAppIntent(context, immersive = true))
                    }

                    setOnClickPendingIntent(
                        R.id.widget_play,
                        controlIntent(
                            context = context,
                            hot = hot,
                            keyCode = KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE,
                            coldAction = "play_pause",
                            requestCode = 2001,
                        ),
                    )

                    if (layoutId == R.layout.widget_xmair_medium || layoutId == R.layout.widget_xmair_large) {
                        setTextViewText(R.id.widget_artist, subtitle)
                        setProgressBar(
                            R.id.widget_progress,
                            1000,
                            if (duration > 0) ((position * 1000L) / duration).toInt().coerceIn(0, 1000) else 0,
                            false,
                        )
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            setColorStateList(
                                R.id.widget_progress,
                                "setProgressTintList",
                                android.content.res.ColorStateList.valueOf(accentColor),
                            )
                        }
                        setOnClickPendingIntent(
                            R.id.widget_rewind,
                            controlIntent(
                                context = context,
                                hot = hot,
                                keyCode = KeyEvent.KEYCODE_MEDIA_REWIND,
                                coldAction = "rewind",
                                requestCode = 2004,
                            ),
                        )
                        setOnClickPendingIntent(
                            R.id.widget_fast_forward,
                            controlIntent(
                                context = context,
                                hot = hot,
                                keyCode = KeyEvent.KEYCODE_MEDIA_FAST_FORWARD,
                                coldAction = "fast_forward",
                                requestCode = 2006,
                            ),
                        )
                        setOnClickPendingIntent(
                            R.id.widget_next,
                            controlIntent(
                                context = context,
                                hot = hot,
                                keyCode = KeyEvent.KEYCODE_MEDIA_NEXT,
                                coldAction = "next",
                                requestCode = 2003,
                            ),
                        )
                    }

                    if (layoutId == R.layout.widget_xmair_medium) {
                        // Hide fast-forward on cramped narrow 4x2 launchers to preserve tap targets
                        setViewVisibility(
                            R.id.widget_fast_forward,
                            if (minWidthDp >= 210) View.VISIBLE else View.GONE,
                        )
                    }

                    if (layoutId == R.layout.widget_xmair_large) {
                        setTextViewText(R.id.widget_time, formatProgressText(position, duration))
                        setOnClickPendingIntent(
                            R.id.widget_previous,
                            controlIntent(
                                context = context,
                                hot = hot,
                                keyCode = KeyEvent.KEYCODE_MEDIA_PREVIOUS,
                                coldAction = "previous",
                                requestCode = 2002,
                            ),
                        )
                    }
                }
                manager.updateAppWidget(id, views)
            }
        }

        private fun formatProgressText(position: Int, duration: Int): String {
            return "${formatSec(position)} / ${formatSec(duration)}"
        }

        private fun formatSec(totalSec: Int): String {
            val s = totalSec.coerceAtLeast(0)
            val h = s / 3600
            val m = (s / 60) % 60
            val rem = s % 60
            return if (h > 0) {
                "%d:%02d:%02d".format(h, m, rem)
            } else {
                "%d:%02d".format(m, rem)
            }
        }

        private fun openAppIntent(context: Context, immersive: Boolean): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                action = if (immersive) ACTION_OPEN_VINYL else ACTION_OPEN_HOME
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                if (immersive) {
                    putExtra("xmair_route", "vinyl_immersive")
                }
            }
            return PendingIntent.getActivity(
                context,
                if (immersive) 2005 else 2000,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun controlIntent(
            context: Context,
            hot: Boolean,
            keyCode: Int,
            coldAction: String,
            requestCode: Int,
        ): PendingIntent {
            if (hot) {
                val intent = Intent(ACTION_MEDIA_BUTTON).apply {
                    component = ComponentName(context.packageName, MEDIA_BUTTON_RECEIVER)
                    putExtra(
                        Intent.EXTRA_KEY_EVENT,
                        KeyEvent(KeyEvent.ACTION_DOWN, keyCode),
                    )
                }
                return PendingIntent.getBroadcast(
                    context,
                    requestCode,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
            }
            val activityIntent = Intent(context, MainActivity::class.java).apply {
                action = "$ACTION_WIDGET_CTRL_PREFIX$coldAction"
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                putExtra("xmair_action", coldAction)
            }
            return PendingIntent.getActivity(
                context,
                requestCode + 100,
                activityIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}

class SmallPlayerWidgetProvider : XMAirWidgetProvider() {
    override val layoutId = R.layout.widget_xmair_small
}

class MediumPlayerWidgetProvider : XMAirWidgetProvider() {
    override val layoutId = R.layout.widget_xmair_medium
}

class LargePlayerWidgetProvider : XMAirWidgetProvider() {
    override val layoutId = R.layout.widget_xmair_large
}
