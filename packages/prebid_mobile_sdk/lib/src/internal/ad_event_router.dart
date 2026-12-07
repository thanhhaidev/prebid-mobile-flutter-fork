import '../generated/prebid_api.g.dart';
import 'native_interop.dart';
import 'session.dart';

/// Single receiver of the Pigeon [AdFlutterApi].
///
/// [AdFlutterApi.setUp] registers exactly one handler for this isolate (a
/// later call replaces it), so the last caller wins. Interstitial, rewarded,
/// and native ads all receive their events through it and therefore must
/// share a single handler — otherwise whichever ad type registered last
/// silently swallows every other type's events (including `onAdLoaded`).
///
/// This router owns that single handler and dispatches each [AdEvent] to the
/// ad registered under its [AdEvent.adId]. Every ad kind takes its id from
/// the same counter (`nextAdId`), so ids never collide across kinds.
class AdEventRouter implements AdFlutterApi {
  AdEventRouter._() {
    // Created with this isolate's first interstitial, rewarded or native ad.
    releasePreviousIsolateAds();
    if (nativeInteropAvailable) AdFlutterApi.setUp(this);
  }

  /// The process-wide router. Created — and registered — on first use.
  static final AdEventRouter instance = AdEventRouter._();

  final Map<int, void Function(AdEvent event)> _handlers = {};

  /// Routes events for [adId] to [handler] until [unregister] is called.
  void register(int adId, void Function(AdEvent event) handler) {
    _handlers[adId] = handler;
  }

  /// Stops routing events for [adId].
  void unregister(int adId) {
    _handlers.remove(adId);
  }

  @override
  Future<void> onAdEvent(AdEvent event) async {
    _handlers[event.adId]?.call(event);
  }
}
