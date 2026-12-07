package org.prebid.mobile.prebid_mobile_sdk

import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * Native → Dart calls of one engine through Pigeon's Native Interop.
 *
 * The Flutter APIs are suspend functions, and the Dart side registers its
 * handlers lazily (on its first ad), so each call looks the handler up when
 * it's made and runs fire-and-forget on the main thread. A call with no
 * handler is dropped; one that fails (a stale handler left by a hot restart)
 * is logged and dropped.
 */
internal class DartCalls(private val binding: FlutterPlugin.FlutterPluginBinding?) {

    // Lazy: JVM unit tests have no main dispatcher.
    private val scopeDelegate = lazy { CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate) }
    private val scope by scopeDelegate

    @Volatile private var cancelled = false

    val adEvents = AdEventSender(this) { AdFlutterApiRegistrar().getInstance(it) }
    val prebidEvents = PrebidEventSender(this) { PrebidEventFlutterApiRegistrar().getInstance(it) }
    val multiformatEvents = MultiformatEventSender(this) { MultiformatFlutterApiRegistrar().getInstance(it) }

    /** Runs [call] with this engine's handler from [lookup], if it has one. */
    internal fun <T : Any> launch(
        lookup: (FlutterPlugin.FlutterPluginBinding) -> T?,
        onNoHandler: () -> Unit = {},
        call: suspend (T) -> Unit,
    ) {
        if (cancelled) return
        scope.launch {
            val api = binding?.let(lookup) ?: return@launch onNoHandler()
            try {
                call(api)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.w(TAG, "Dart call failed", e)
                onNoHandler()
            }
        }
    }

    /** Cancels the calls in flight; later ones are dropped. */
    fun cancel() {
        cancelled = true
        if (scopeDelegate.isInitialized()) scope.cancel()
    }

    private companion object {
        const val TAG = "PrebidMobileSdk"
    }
}

/** [AdFlutterApi] calls (ad events) of one engine. */
internal class AdEventSender(
    private val dart: DartCalls,
    private val lookup: (FlutterPlugin.FlutterPluginBinding) -> AdFlutterApi?,
) {
    fun onAdEvent(event: AdEvent) = dart.launch(lookup) { it.onAdEvent(event) }
}

/** [PrebidEventFlutterApi] calls (bid responses, logs) of one engine. */
internal class PrebidEventSender(
    private val dart: DartCalls,
    private val lookup: (FlutterPlugin.FlutterPluginBinding) -> PrebidEventFlutterApi?,
) {
    fun onBidResponse(request: String?, response: String?) = dart.launch(lookup) { it.onBidResponse(request, response) }

    fun onLog(level: Long, message: String) = dart.launch(lookup) { it.onLog(level, message) }
}

/** [MultiformatFlutterApi] calls (refreshed demand) of one engine. */
internal class MultiformatEventSender(
    private val dart: DartCalls,
    private val lookup: (FlutterPlugin.FlutterPluginBinding) -> MultiformatFlutterApi?,
) {
    /** [onNoHandler] runs when no Dart handler took [result]. */
    fun onDemandRefreshed(adId: Long, result: MultiformatBidResult, onNoHandler: () -> Unit) =
        dart.launch(lookup, onNoHandler) { it.onDemandRefreshed(adId, result) }
}
