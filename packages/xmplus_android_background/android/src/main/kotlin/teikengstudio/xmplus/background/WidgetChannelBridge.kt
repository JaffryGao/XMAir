package teikengstudio.xmplus.background

import android.content.Context
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Unidirectional bridge allowing the `:app` module to handle engine-level
 * widget updates from headless/background FlutterEngines without violating
 * `:app -> :xmplus_android_background` Gradle dependency order.
 */
object WidgetChannelBridge {
    const val CHANNEL = "teikengstudio.xmplus/widget"

    @Volatile
    var handler: ((Context, MethodCall, MethodChannel.Result) -> Unit)? = null
}
