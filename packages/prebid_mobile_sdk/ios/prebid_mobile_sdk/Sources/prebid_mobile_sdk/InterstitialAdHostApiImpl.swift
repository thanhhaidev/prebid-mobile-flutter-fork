import Flutter
import PrebidMobile
import UIKit

/// InterstitialAdHostApi: rendering interstitials (Prebid renders).
final class InterstitialAdHostApiImpl: InterstitialAdHostApi {
    private let flutterApi: AdEventSender
    let store: FullscreenAdStore

    init(flutterApi: AdEventSender) {
        self.flutterApi = flutterApi
        store = FullscreenAdStore(flutterApi: flutterApi)
    }

    func loadAd(
        adId: Int64,
        configId: String,
        adFormats: [String]?,
        videoConfig: VideoParametersConfig?,
        impOrtbConfig: String?,
        globalOrtbConfig: String?,
        controls: FullscreenControlsConfig?,
        pbAdSlot: String?,
        adPosition: Int64?
    ) throws {
        // A reload replaces the previous unit, which must stop sending events
        // under this ad id.
        try destroy(adId: adId)
        let handler = BidKeepingInterstitialHandler()
        let adUnit: InterstitialRenderingAdUnit
        if let minSize = controls?.minSizePercentage {
            adUnit = InterstitialRenderingAdUnit(configID: configId, minSizePercentage: minSize, eventHandler: handler)
        } else {
            adUnit = InterstitialRenderingAdUnit(configID: configId, eventHandler: handler)
        }
        // Prebid iOS has no pbAdSlot setter on rendering units: send it in the imp.
        if let config = impOrtb(impOrtbConfig, pbAdSlot: pbAdSlot) { adUnit.setImpORTBConfig(config) }
        if let globalOrtbConfig = globalOrtbConfig { adUnit.setGlobalORTBConfig(globalOrtbConfig) }
        controls?.apply(to: adUnit)
        if let formats = adFormatSet(adFormats) { adUnit.adFormats = formats }

        // videoParameters is get-only but returns the ad unit's live
        // (reference-type) parameters, so configure it in place.
        videoConfig?.apply(to: adUnit.videoParameters)

        let delegate = InterstitialDelegate(adId: adId, flutterApi: flutterApi, handler: handler)
        if let pos = adPosition.flatMap({ AdPosition(rawValue: Int($0)) }) { adUnit.adPosition = pos }
        adUnit.delegate = delegate

        store.put(adId, adUnit, delegate: delegate)
        adUnit.loadAd()
    }

    func show(adId: Int64) throws {
        store.show(adId)
    }

    func destroy(adId: Int64) throws {
        store.remove(adId)
    }
}

private final class InterstitialDelegate: NSObject, InterstitialAdUnitDelegate {
    let adId: Int64
    let flutterApi: AdEventSender
    let handler: BidKeepingInterstitialHandler

    init(adId: Int64, flutterApi: AdEventSender, handler: BidKeepingInterstitialHandler) {
        self.adId = adId
        self.flutterApi = flutterApi
        self.handler = handler
    }

    func interstitialDidReceiveAd(_ interstitial: InterstitialRenderingAdUnit) {
        let event = AdEvent(adId: adId, eventName: "onAdLoaded", winningBid: handler.bidResponse?.winningBidData)
        flutterApi.onAdEvent(event: event)
    }

    func interstitial(_ interstitial: InterstitialRenderingAdUnit, didFailToReceiveAdWithError error: Error?) {
        flutterApi.onAdEvent(
            event: AdEvent(adId: adId, eventName: "onAdFailed", error: PrebidErrorFormatter.describe(error))
        )
    }

    func interstitialWillPresentAd(_ interstitial: InterstitialRenderingAdUnit) {
        flutterApi.onAdEvent(event: AdEvent(adId: adId, eventName: "onAdDisplayed"))
    }

    func interstitialDidDismissAd(_ interstitial: InterstitialRenderingAdUnit) {
        flutterApi.onAdEvent(event: AdEvent(adId: adId, eventName: "onAdClosed"))
    }

    func interstitialDidClickAd(_ interstitial: InterstitialRenderingAdUnit) {
        flutterApi.onAdEvent(event: AdEvent(adId: adId, eventName: "onAdClicked"))
    }

    func interstitialDidExpireAd(_ interstitial: InterstitialRenderingAdUnit) {
        flutterApi.onAdEvent(event: AdEvent(adId: adId, eventName: "onAdExpired"))
    }
}
