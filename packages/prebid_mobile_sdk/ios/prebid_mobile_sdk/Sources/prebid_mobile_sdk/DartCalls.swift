import Flutter

/// Native → Dart calls of one engine through Pigeon's Native Interop.
///
/// The Flutter APIs are async, and the Dart side registers its handlers
/// lazily (on its first ad), so each call looks the handler up when it's made
/// and runs fire-and-forget on the main actor. A call with no handler is
/// dropped; one that fails (a stale handler left by a hot restart) is logged
/// and dropped.
final class DartCalls {
    private weak var registrar: FlutterPluginRegistrar?
    private var cancelled = false

    var adEvents: AdEventSender { AdEventSender(dart: self) }
    var prebidEvents: PrebidEventSender { PrebidEventSender(dart: self) }
    var multiformatEvents: MultiformatEventSender { MultiformatEventSender(dart: self) }

    init(registrar: FlutterPluginRegistrar?) {
        self.registrar = registrar
    }

    /// Runs `call` with this engine's handler from `lookup`, if it has one;
    /// `onNoHandler` runs when it has none or the call fails.
    func launch<T>(
        lookup: @escaping (FlutterPluginRegistrar) -> T?,
        onNoHandler: @escaping () -> Void = {},
        call: @escaping (T) async throws -> Void
    ) {
        Task { @MainActor [weak self] in
            guard let self, !self.cancelled else { return }
            guard let registrar = self.registrar, let api = lookup(registrar) else {
                return onNoHandler()
            }
            do {
                try await call(api)
            } catch {
                NSLog("PrebidMobileSdk: Dart call failed: \(error)")
                onNoHandler()
            }
        }
    }

    /// Drops the calls not started yet and every later one.
    func cancel() {
        cancelled = true
    }
}

/// `AdFlutterApi` calls (ad events) of one engine.
final class AdEventSender {
    private let dart: DartCalls

    init(dart: DartCalls) {
        self.dart = dart
    }

    func onAdEvent(event: AdEvent) {
        dart.launch(
            lookup: { AdFlutterApiRegistrar.getInstance(registrar: $0) },
            call: { try await $0.onAdEvent(event: event) }
        )
    }

    /// Reports `onAdFailed` with `error` for `adId`.
    func sendAdFailed(_ adId: Int64, _ error: String) {
        onAdEvent(event: AdEvent(adId: adId, eventName: "onAdFailed", error: error))
    }
}

/// `PrebidEventFlutterApi` calls (bid responses, logs) of one engine.
final class PrebidEventSender {
    private let dart: DartCalls

    init(dart: DartCalls) {
        self.dart = dart
    }

    func onBidResponse(request: String?, response: String?) {
        dart.launch(
            lookup: { PrebidEventFlutterApiRegistrar.getInstance(registrar: $0) },
            call: { try await $0.onBidResponse(request: request, response: response) }
        )
    }

    func onLog(level: Int64, message: String) {
        dart.launch(
            lookup: { PrebidEventFlutterApiRegistrar.getInstance(registrar: $0) },
            call: { try await $0.onLog(level: level, message: message) }
        )
    }
}

/// `MultiformatFlutterApi` calls (refreshed demand) of one engine.
final class MultiformatEventSender {
    private let dart: DartCalls

    init(dart: DartCalls) {
        self.dart = dart
    }

    /// `onNoHandler` runs when no Dart handler took `result`.
    func onDemandRefreshed(adId: Int64, result: MultiformatBidResult, onNoHandler: @escaping () -> Void = {}) {
        dart.launch(
            lookup: { MultiformatFlutterApiRegistrar.getInstance(registrar: $0) },
            onNoHandler: onNoHandler,
            call: { try await $0.onDemandRefreshed(adId: adId, result: result) }
        )
    }
}
