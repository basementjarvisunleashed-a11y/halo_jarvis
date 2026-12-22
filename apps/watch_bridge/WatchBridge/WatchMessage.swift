import Foundation

/// WatchConnectivity contract v1 — see protocol/watch-connectivity.md.
/// The watch never holds the bridge token and never talks BLE to Halo;
/// everything routes through the iPhone bridge app.
enum WatchContract {
    static let version = 1

    enum Key {
        static let version = "v"
        static let type = "type"
        static let id = "id"
        static let timestamp = "ts"
        static let payload = "payload"
    }

    enum MessageType: String {
        // Watch -> iPhone
        case ask
        case statusRequest = "status_request"
        case cancel
        case ping
        // iPhone -> Watch
        case ack
        case token
        case answer
        case status
        case error
    }

    enum AskMode: String {
        case text
        case voice
        case vision
    }

    enum AskSource: String {
        case dictation
        case quickPrompt = "quick-prompt"
        case typed
    }

    enum AckState: String {
        case queued
        case sent
        case thinking
        case pong
    }

    enum ErrorCode: String {
        case iPhoneUnreachable = "iphone_unreachable"
        case sessionNotActivated = "session_not_activated"
        case haloDisconnected = "halo_disconnected"
        case gatewayUnreachable = "gateway_unreachable"
        case gatewayAuth = "gateway_auth"
        case modelUnavailable = "model_unavailable"
        case timeout
        case cancelled
        case badMessage = "bad_message"
        case unsupportedVersion = "unsupported_version"
        case `internal`
    }
}

/// One decoded envelope from the iPhone.
struct WatchEnvelope {
    let type: WatchContract.MessageType
    let id: String
    let payload: [String: Any]

    init?(dictionary: [String: Any]) {
        guard let rawType = dictionary[WatchContract.Key.type] as? String,
              let type = WatchContract.MessageType(rawValue: rawType) else {
            return nil
        }
        self.type = type
        self.id = dictionary[WatchContract.Key.id] as? String ?? ""
        self.payload = dictionary[WatchContract.Key.payload] as? [String: Any] ?? [:]
    }
}

enum WatchMessageFactory {
    static func envelope(type: WatchContract.MessageType,
                         id: String = UUID().uuidString,
                         payload: [String: Any]) -> [String: Any] {
        [
            WatchContract.Key.version: WatchContract.version,
            WatchContract.Key.type: type.rawValue,
            WatchContract.Key.id: id,
            WatchContract.Key.timestamp: Date().timeIntervalSince1970,
            WatchContract.Key.payload: payload,
        ]
    }

    static func ask(id: String,
                    prompt: String,
                    mode: WatchContract.AskMode,
                    source: WatchContract.AskSource,
                    quickPromptID: String? = nil) -> [String: Any] {
        var payload: [String: Any] = [
            "prompt": prompt,
            "mode": mode.rawValue,
            "source": source.rawValue,
        ]
        if let quickPromptID {
            payload["quick_prompt_id"] = quickPromptID
        }
        return envelope(type: .ask, id: id, payload: payload)
    }

    static func statusRequest() -> [String: Any] {
        envelope(type: .statusRequest, payload: [:])
    }

    static func cancel(targetID: String) -> [String: Any] {
        envelope(type: .cancel, payload: ["target_id": targetID])
    }

    static func ping() -> [String: Any] {
        envelope(type: .ping, payload: [:])
    }
}

/// Last known Jarvis status, mirrored from iPhone `status` messages and
/// application context. Also written to the shared app-group defaults so
/// the complication can render without waking the app.
struct JarvisStatus: Equatable {
    var haloConnected: Bool = false
    var gatewayReachable: Bool = false
    var model: String = ""
    var haloBatteryPct: Int = -1

    init() {}

    init(payload: [String: Any]) {
        haloConnected = payload["halo_connected"] as? Bool ?? false
        gatewayReachable = payload["gateway_reachable"] as? Bool ?? false
        model = payload["model"] as? String ?? ""
        haloBatteryPct = payload["halo_battery_pct"] as? Int ?? -1
    }

    var headline: String {
        if haloConnected && gatewayReachable { return "Jarvis ready" }
        if gatewayReachable { return "Halo offline" }
        if haloConnected { return "Acer unreachable" }
        return "Jarvis offline"
    }

    func saveSnapshot() {
        let defaults = UserDefaults(suiteName: WatchContract.appGroupID)
        defaults?.set(haloConnected, forKey: "halo_connected")
        defaults?.set(gatewayReachable, forKey: "gateway_reachable")
        defaults?.set(model, forKey: "model")
        defaults?.set(haloBatteryPct, forKey: "halo_battery_pct")
        defaults?.set(Date().timeIntervalSince1970, forKey: "status_ts")
    }

    static func loadSnapshot() -> JarvisStatus {
        let defaults = UserDefaults(suiteName: WatchContract.appGroupID)
        var status = JarvisStatus()
        status.haloConnected = defaults?.bool(forKey: "halo_connected") ?? false
        status.gatewayReachable = defaults?.bool(forKey: "gateway_reachable") ?? false
        status.model = defaults?.string(forKey: "model") ?? ""
        status.haloBatteryPct = defaults?.object(forKey: "halo_battery_pct") as? Int ?? -1
        return status
    }
}

extension WatchContract {
    /// Must match the App Group entitlement on both the watch app and the
    /// complication extension. Replace the team prefix in Xcode.
    static let appGroupID = "group.com.hgx.halojarvis"
}
