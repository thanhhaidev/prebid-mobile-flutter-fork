import 'package:prebid_mobile_sdk/src/generated/prebid_api.g.dart';
import 'package:prebid_mobile_sdk/src/internal/ad_event_router.dart';
import 'package:prebid_mobile_sdk/src/internal/multiformat_event_router.dart';
import 'package:prebid_mobile_sdk/src/prebid_mobile.dart';

// The native side reaches these receivers through Pigeon's Native Interop,
// which a desktop test host doesn't have: tests call them directly.

/// Delivers [event] the way the native side does, through the
/// `AdFlutterApi` receiver.
Future<void> sendAdEvent(AdEvent event) =>
    AdEventRouter.instance.onAdEvent(event);

/// Delivers Prebid's `onDemandRefreshed` for [adId] through the
/// `MultiformatFlutterApi` receiver.
Future<void> sendDemandRefreshed(int adId, MultiformatBidResult result) =>
    MultiformatEventRouter.instance.onDemandRefreshed(adId, result);

/// Delivers a bid request / response pair through `PrebidEventFlutterApi`.
Future<void> sendBidResponse(String? request, String? response) =>
    prebidEventReceiver().onBidResponse(request, response);

/// Delivers a Prebid log message through `PrebidEventFlutterApi`.
Future<void> sendLog(int level, String message) =>
    prebidEventReceiver().onLog(level, message);
