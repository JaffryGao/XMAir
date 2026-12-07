package teikengstudio.xmplus

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.view.KeyEvent
import android.widget.RemoteViews

abstract class XMAirWidgetProvider : AppWidgetProvider() {
    protected abstract val layoutId: Int

    override fun onUpdate(
        context: Context,
        manager: AppWidgetManager,
        widgetIds: IntArray
    ) {
        render(context, manager, widgetIds, layoutId)
    }

    companion object {
        private const val PREFS = "xmair_widget"
        private const val ACTION_MEDIA_BUTTON = "android.intent.action.MEDIA_BUTTON"
        private const val MEDIA_BUTTON_RECEIVER =
            "com.ryanheise.audioservice.MediaButtonReceiver"

        fun updatePlayback(
            context: Context,
            title: String,
            artist: String,
            playing: Boolean,
            position: Int,
            duration: Int,
            coverPath: String?
        ) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString("title", title)
                .putString("artist", artist)
                .putBoolean("playing", playing)
                .putInt("position", position.coerceAtLeast(0))
                .putInt("duration", duration.coerceAtLeast(0))
                .putString("coverPath", coverPath)
                .apply()
            refresh(context, SmallPlayerWidgetProvider::class.java, R.layout.widget_xmair_small)
            refresh(context, MediumPlayerWidgetProvider::class.java, R.layout.widget_xmair_medium)
        }

        private fun refresh(context: Context, provider: Class<*>, layoutId: Int) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, provider))
            render(context, manager, ids, layoutId)
        }

        private fun render(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray,
            layoutId: Int
        ) {
            if (ids.isEmpty()) return
            val state = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val title = state.getString("title", "").orEmpty().ifBlank { "开始收听" }
            val artist = state.getString("artist", "").orEmpty().ifBlank { "XMAir" }
            val playing = state.getBoolean("playing", false)
            val position = state.getInt("position", 0)
            val duration = state.getInt("duration", 0)
            val coverPath = state.getString("coverPath", null)

            ids.forEach { id ->
                val views = RemoteViews(context.packageName, layoutId).apply {
                    setTextViewText(R.id.widget_title, title)
                    if (layoutId == R.layout.widget_xmair_medium) {
                        setTextViewText(R.id.widget_artist, artist)
                        setProgressBar(
                            R.id.widget_progress,
                            1000,
                            if (duration > 0) (position * 1000L / duration).toInt() else 0,
                            duration <= 0
                        )
                    }
                    setImageViewResource(
                        R.id.widget_play,
                        if (playing) android.R.drawable.ic_media_pause
                        else android.R.drawable.ic_media_play
                    )
                    setOnClickPendingIntent(R.id.widget_root, openApp(context))
                    setOnClickPendingIntent(R.id.widget_title, openApp(context))
                    setOnClickPendingIntent(R.id.widget_cover, openApp(context))
                    setOnClickPendingIntent(R.id.widget_play, mediaButton(context, 85, 2001))
                    if (layoutId == R.layout.widget_xmair_medium) {
                        setOnClickPendingIntent(
                            R.id.widget_previous,
                            mediaButton(context, KeyEvent.KEYCODE_MEDIA_PREVIOUS, 2002)
                        )
                        setOnClickPendingIntent(
                            R.id.widget_next,
                            mediaButton(context, KeyEvent.KEYCODE_MEDIA_NEXT, 2003)
                        )
                    }
                    if (!coverPath.isNullOrBlank()) {
                        try {
                            BitmapFactory.decodeFile(coverPath)?.let {
                                setImageViewBitmap(R.id.widget_cover, it)
                            }
                        } catch (_: Exception) {
                            // The launcher icon remains as the artwork fallback.
                        }
                    } else {
                        setImageViewResource(R.id.widget_cover, R.mipmap.ic_launcher)
                    }
                }
                manager.updateAppWidget(id, views)
            }
        }

        private fun openApp(context: Context): PendingIntent {
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java)
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            return PendingIntent.getActivity(
                context,
                2000,
                launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun mediaButton(context: Context, keyCode: Int, requestCode: Int): PendingIntent {
            val intent = Intent(ACTION_MEDIA_BUTTON).apply {
                component = ComponentName(context.packageName, MEDIA_BUTTON_RECEIVER)
                putExtra(
                    Intent.EXTRA_KEY_EVENT,
                    KeyEvent(KeyEvent.ACTION_DOWN, keyCode)
                )
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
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
