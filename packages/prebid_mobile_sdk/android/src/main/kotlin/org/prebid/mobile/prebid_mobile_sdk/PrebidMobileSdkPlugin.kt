package org.prebid.mobile.prebid_mobile_sdk

import android.app.Activity
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

/**
 * Entry point of the core plugin: registers the Pigeon host APIs (Native
 * Interop, per engine) and the banner / native platform views, and ties
 * fullscreen ads to the Activity.
 */
class PrebidMobileSdkPlugin :
    FlutterPlugin,
    ActivityAware {

    private var activity: Activity? = null
    private lateinit var dart: DartCalls
    private lateinit var flutterApi: AdEventSender
    private lateinit var prebidMobileApi: PrebidMobileHostApiImpl
    private lateinit var targetingApi: TargetingHostApiImpl
    private lateinit var interstitialApi: InterstitialAdHostApiImpl
    private lateinit var rewardedApi: RewardedAdHostApiImpl
    private lateinit var nativeApi: NativeAdHostApiImpl
    private lateinit var multiformatApi: MultiformatAdHostApiImpl
    private lateinit var instreamApi: InstreamVideoAdHostApiImpl
    private lateinit var bannerApi: BannerAdHostApiImpl
    private val nativeAdStore = NativeAdStore()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val messenger = binding.binaryMessenger
        val context = binding.applicationContext
        dart = DartCalls(binding)
        flutterApi = dart.adEvents

        prebidMobileApi = PrebidMobileHostApiImpl(context, dart.prebidEvents, ::releaseAds)
        targetingApi = TargetingHostApiImpl(context)
        interstitialApi = InterstitialAdHostApiImpl(flutterApi) { activity }
        rewardedApi = RewardedAdHostApiImpl(flutterApi) { activity }
        nativeApi = NativeAdHostApiImpl(flutterApi, nativeAdStore)
        multiformatApi = MultiformatAdHostApiImpl(dart.multiformatEvents) { activity }
        instreamApi = InstreamVideoAdHostApiImpl()
        bannerApi = BannerAdHostApiImpl(messenger, context) { activity }

        // Pigeon Native Interop: each registration belongs to this engine,
        // and Dart calls reach the instance of the engine making them.
        PrebidMobileHostApiRegistrar().register(prebidMobileApi, binding)
        TargetingHostApiRegistrar().register(targetingApi, binding)
        InterstitialAdHostApiRegistrar().register(interstitialApi, binding)
        RewardedAdHostApiRegistrar().register(rewardedApi, binding)
        NativeAdHostApiRegistrar().register(nativeApi, binding)
        MultiformatAdHostApiRegistrar().register(multiformatApi, binding)
        InstreamVideoAdHostApiRegistrar().register(instreamApi, binding)
        BannerAdHostApiRegistrar().register(bannerApi, binding)

        binding.platformViewRegistry.registerViewFactory(
            BANNER_VIEW_TYPE,
            BannerAdViewFactory(messenger, bannerApi) { activity },
        )
        binding.platformViewRegistry.registerViewFactory(
            NATIVE_VIEW_TYPE,
            NativeAdViewFactory(messenger, flutterApi, nativeAdStore),
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // Only this engine's registrations: other engines keep theirs.
        PrebidMobileHostApiRegistrar().unregister(prebidMobileApi, binding)
        TargetingHostApiRegistrar().unregister(targetingApi, binding)
        InterstitialAdHostApiRegistrar().unregister(interstitialApi, binding)
        RewardedAdHostApiRegistrar().unregister(rewardedApi, binding)
        NativeAdHostApiRegistrar().unregister(nativeApi, binding)
        MultiformatAdHostApiRegistrar().unregister(multiformatApi, binding)
        InstreamVideoAdHostApiRegistrar().unregister(instreamApi, binding)
        BannerAdHostApiRegistrar().unregister(bannerApi, binding)
        prebidMobileApi.clearEventDelegate()
        prebidMobileApi.clearLogger()
        // Stop auto-refresh timers and viewability polls, which would
        // otherwise keep running (and the engine's objects alive) for the
        // rest of the process.
        releaseAds()
        dart.cancel()
    }

    private fun releaseAds() {
        destroyFullscreenAds(reason = null)
        nativeApi.destroyAll()
        multiformatApi.destroyAll()
        instreamApi.destroyAll()
        bannerApi.destroyAll()
        nativeAdStore.clear()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
        // The Activity is destroyed and re-created; units built with it
        // (Prebid shows them in a Dialog on that Activity) can't be shown on
        // the new one, so release them like onDetachedFromActivity.
        destroyFullscreenAds(reason = "The Activity was re-created for a configuration change")
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivity() {
        activity = null
        // Fullscreen ad units hold the Activity they were built with; release
        // them with it instead of leaking it until Dart calls destroy().
        destroyFullscreenAds(reason = "The Activity was destroyed")
    }

    private fun destroyFullscreenAds(reason: String?) {
        val ids = interstitialApi.destroyAll() + rewardedApi.destroyAll()
        if (reason != null) ids.forEach { flutterApi.sendAdFailed(it, reason) }
    }

    private companion object {
        const val BANNER_VIEW_TYPE = "prebid_mobile_sdk/banner_ad"
        const val NATIVE_VIEW_TYPE = "prebid_mobile_sdk/native_ad"
    }
}
