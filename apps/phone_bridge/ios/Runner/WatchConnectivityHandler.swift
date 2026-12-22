import Flutter
import Foundation
import WatchConnectivity

/// Native WatchConnectivity glue for the Halo Jarvis bridge.
///
/// Implements the transport half of protocol/watch-connectivity.md v1:
/// the watch never talks BLE to Halo and never holds the bridge token.
/// This handler is deliberately thin: it owns WCSession, forwards every
/// watch envelope to Dart over an EventChannel, and sends Dart-built
/// envelopes back (sendMessage when reachable, transferUserInfo FIFO
/// otherwise, updateApplicationContext for the status snapshot).
/// All ask/streaming logic lives in Dart (lib/watch_bridge.dart + main).
///
/// Channels:
///   MethodChannel  "halo_jarvis/watch"        activate/send/updateContext
///   EventChannel   "halo_jarvis/watch_events"  incoming envelopes + session meta
final class WatchConnectivityHandler: NSObject, FlutterStreamHandler, WCSessionDelegate {
    static let methodChannelName = "halo_jarvis/watch"
    static let eventChannelName = "halo_jarvis/watch_events"
    static let supportedVersion = 1

    private var eventSink: FlutterEventSink?
    private var pendingEvents: [[String: Any]] = []

    static func register(with registrar: FlutterPluginRegistrar) {
        let handler = WatchConnectivityHandler()
        let methods = FlutterMethodChannel(
            name: methodChannelName, binaryMessenger: registrar.messenger())
        methods.setMethodCallHandler { call, result in
            handler.handle(call, result: result)
        }
        let events = FlutterEventChannel(
            name: eventChannelName, binaryMessenger: registrar.messenger())
        events.setStreamHandler(handler)
        handler.activate()
    }

    // MARK: - Method channel (Dart -> native)

    private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "activate":
            activate()
            result(sessionState())
        case "send":
            guard let envelope = call.arguments as? [String: Any] else {
                result(FlutterError(code: "bad_message",
                                    message: "send expects an envelope dictionary",
                                    details: nil))
                return
            }
            result(send(envelope))
        case "updateContext":
            guard let envelope = call.arguments as? [String: Any] else {
                result(FlutterError(code: "bad_message",
                                    message: "updateContext expects an envelope dictionary",
                                    details: nil))
                return
            }
            do {
                try WCSession.default.updateApplicationContext(envelope)
                result(true)
            } catch {
                result(FlutterError(code: "internal",
                                    message: error.localizedDescription,
                                    details: nil))
            }
        case "state":
            result(sessionState())
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState != .activated {
            session.activate()
        }
    }

    private func sessionState() -> [String: Any] {
        guard WCSession.isSupported() else {
            return ["supported": false, "activated": false, "reachable": false]
        }
        let session = WCSession.default
        return [
            "supported": true,
            "activated": session.activationState == .activated,
            "reachable": session.isReachable,
            "paired": session.isPaired,
            "watchAppInstalled": session.isWatchAppInstalled,
        ]
    }

    /// Returns "message" (reachable), "userInfo" (queued FIFO), or
    /// "not_activated". Token/answer/error follow the same rule.
    private func send(_ envelope: [String: Any]) -> String {
        guard WCSession.isSupported() else { return "not_activated" }
        let session = WCSession.default
        guard session.activationState == .activated else {
            return "not_activated"
        }
        if session.isReachable {
            session.sendMessage(envelope, replyHandler: nil) { [weak self] error in
                // Reachability raced: fall back to the FIFO queue so the
                // answer is not lost.
                _ = self
                session.transferUserInfo(envelope)
                NSLog("WatchConnectivity sendMessage failed, queued: \(error.localizedDescription)")
            }
            return "message"
        }
        session.transferUserInfo(envelope)
        return "userInfo"
    }

    // MARK: - Event channel (native -> Dart)

    func onListen(withArguments arguments: Any?,
                  eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        eventSink = events
        for event in pendingEvents { events(event) }
        pendingEvents.removeAll()
        events(["type": "_session", "payload": sessionState()])
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        return nil
    }

    private func emit(_ event: [String: Any]) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let sink = self.eventSink {
                sink(event)
            } else {
                // Dart not listening yet (cold start from queued ask):
                // buffer so no watch ask is dropped.
                self.pendingEvents.append(event)
            }
        }
    }

    private func envelope(type: String, targetId: String,
                          payload: [String: Any]) -> [String: Any] {
        var body = payload
        body["target_id"] = targetId
        return [
            "v": Self.supportedVersion,
            "type": type,
            "id": UUID().uuidString,
            "ts": Date().timeIntervalSince1970,
            "payload": body,
        ]
    }

    /// Immediate reply for reachable messages: the reply IS the ack per
    /// contract (thinking for ask, pong for ping). Dart sends the
    /// token/answer/error follow-ups as separate messages. Queued
    /// (transferUserInfo) asks get their ack from Dart instead.
    private func immediateReply(for message: [String: Any]) -> [String: Any] {
        let id = message["id"] as? String ?? ""
        let version = message["v"] as? Int ?? 0
        if version > Self.supportedVersion {
            return envelope(type: "error", targetId: id, payload: [
                "code": "unsupported_version",
                "message": "Watch contract v\(version) is newer than iPhone v\(Self.supportedVersion).",
            ])
        }
        switch message["type"] as? String {
        case "ping":
            return envelope(type: "ack", targetId: id, payload: ["state": "pong"])
        case "ask":
            return envelope(type: "ack", targetId: id, payload: ["state": "thinking"])
        default:
            return envelope(type: "ack", targetId: id, payload: ["state": "sent"])
        }
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession,
                 activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        emit(["type": "_session", "payload": sessionState()])
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        emit(["type": "_session", "payload": sessionState()])
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // Watch switching: re-activate for the newly paired watch.
        session.activate()
    }

    func session(_ session: WCSession,
                 didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        replyHandler(immediateReply(for: message))
        var forwarded = message
        forwarded["_via"] = "message"
        emit(forwarded)
    }

    func session(_ session: WCSession,
                 didReceiveMessage message: [String: Any]) {
        var forwarded = message
        forwarded["_via"] = "message"
        emit(forwarded)
    }

    func session(_ session: WCSession,
                 didReceiveUserInfo userInfo: [String: Any] = [:]) {
        var forwarded = userInfo
        forwarded["_via"] = "userInfo"
        emit(forwarded)
    }

    func session(_ session: WCSession,
                 didReceiveApplicationContext applicationContext: [String: Any]) {
        var forwarded = applicationContext
        forwarded["_via"] = "context"
        emit(forwarded)
    }
}
