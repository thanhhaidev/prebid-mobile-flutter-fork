import Flutter
import UIKit

/// Entry point of the core plugin: registers the Pigeon host APIs (Native
/// Interop, per engine) and the banner / native platform views.
public final class PrebidMobileSdkPlugin: NSObject, FlutterPlugin {
    static let bannerViewType = "prebid_mobile_sdk/banner_ad"
    static let nativeViewType = "prebid_mobile_sdk/native_ad"

    private let nativeAdStore = NativeAdStore()
    private var dart: DartCalls?
    private var prebidMobileApi: PrebidMobileHostApiImpl?
    private var targetingApi: TargetingHostApiImpl?
    private var interstitialApi: InterstitialAdHostApiImpl?
    private var rewardedApi: RewardedAdHostApiImpl?
    private var nativeApi: NativeAdHostApiImpl?
    private var multiformatApi: MultiformatAdHostApiImpl?
    private var instreamApi: InstreamVideoAdHostApiImpl?
    private var bannerApi: BannerAdHostApiImpl?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let messenger = registrar.messenger()
        let dart = DartCalls(registrar: registrar)
        let flutterApi = dart.adEvents
        let instance = PrebidMobileSdkPlugin()

        let prebidMobileApi = PrebidMobileHostApiImpl(
            eventFlutterApi: dart.prebidEvents,
            releaseAds: { [weak instance] in instance?.releaseAllAds() }
        )
        let targetingApi = TargetingHostApiImpl()
        let interstitialApi = InterstitialAdHostApiImpl(flutterApi: flutterApi)
        let rewardedApi = RewardedAdHostApiImpl(flutterApi: flutterApi)
        // Fullscreen ads present in this engine's window; banners are found there.
        let engineWindow: () -> UIWindow? = { [weak registrar] in registrar?.viewController?.viewIfLoaded?.window }
        interstitialApi.store.engineWindow = engineWindow
        rewardedApi.store.engineWindow = engineWindow
        let nativeApi = NativeAdHostApiImpl(flutterApi: flutterApi, store: instance.nativeAdStore)
        let multiformatApi = MultiformatAdHostApiImpl(flutterApi: dart.multiformatEvents)
        multiformatApi.engineWindow = engineWindow
        let instreamApi = InstreamVideoAdHostApiImpl()
        let bannerApi = BannerAdHostApiImpl(messenger: messenger)
        instance.dart = dart
        instance.prebidMobileApi = prebidMobileApi
        instance.targetingApi = targetingApi
        instance.interstitialApi = interstitialApi
        instance.rewardedApi = rewardedApi
        instance.nativeApi = nativeApi
        instance.multiformatApi = multiformatApi
        instance.instreamApi = instreamApi
        instance.bannerApi = bannerApi

        // Pigeon Native Interop: each registration belongs to this engine,
        // and Dart calls reach the instance of the engine making them.
        PrebidMobileHostApiSetup.register(api: prebidMobileApi, registrar: registrar)
        TargetingHostApiSetup.register(api: targetingApi, registrar: registrar)
        InterstitialAdHostApiSetup.register(api: interstitialApi, registrar: registrar)
        RewardedAdHostApiSetup.register(api: rewardedApi, registrar: registrar)
        NativeAdHostApiSetup.register(api: nativeApi, registrar: registrar)
        MultiformatAdHostApiSetup.register(api: multiformatApi, registrar: registrar)
        InstreamVideoAdHostApiSetup.register(api: instreamApi, registrar: registrar)
        BannerAdHostApiSetup.register(api: bannerApi, registrar: registrar)

        registrar.register(
            BannerAdViewFactory(messenger: messenger, preloaded: bannerApi),
            withId: bannerViewType
        )
        registrar.register(
            NativeAdViewFactory(messenger: messenger, store: instance.nativeAdStore),
            withId: nativeViewType
        )

        // Published so the engine calls detachFromEngine(for:) on teardown.
        registrar.publish(instance)
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        // Only this engine's registrations: other engines keep theirs.
        if let api = prebidMobileApi { PrebidMobileHostApiSetup.unregister(api: api, registrar: registrar) }
        if let api = targetingApi { TargetingHostApiSetup.unregister(api: api, registrar: registrar) }
        if let api = interstitialApi { InterstitialAdHostApiSetup.unregister(api: api, registrar: registrar) }
        if let api = rewardedApi { RewardedAdHostApiSetup.unregister(api: api, registrar: registrar) }
        if let api = nativeApi { NativeAdHostApiSetup.unregister(api: api, registrar: registrar) }
        if let api = multiformatApi { MultiformatAdHostApiSetup.unregister(api: api, registrar: registrar) }
        if let api = instreamApi { InstreamVideoAdHostApiSetup.unregister(api: api, registrar: registrar) }
        if let api = bannerApi { BannerAdHostApiSetup.unregister(api: api, registrar: registrar) }
        // Stop auto-refresh and viewability timers, which would otherwise
        // keep running for the rest of the process.
        releaseAllAds()
        prebidMobileApi?.clearEventDelegate()
        prebidMobileApi?.clearLogger()
        dart?.cancel()
    }

    private func releaseAllAds() {
        interstitialApi?.store.removeAll()
        rewardedApi?.store.removeAll()
        nativeApi?.destroyAll()
        multiformatApi?.destroyAll()
        instreamApi?.destroyAll()
        bannerApi?.destroyAll()
    }
}
