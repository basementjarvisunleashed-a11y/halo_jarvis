import Foundation
import WatchConnectivity
import WatchKit

/// Owns the WatchConnectivity session and all watch-side state.
///
/// Lifecycle: `activate()` at launch -> wait for `.activated` ->
/// send asks via `sendMessage` when reachable, else queue with
/// `transferUserInfo`. One in-flight ask at a time; extras queue locally.
@MainActor
final class JarvisWatchModel: NSObject, ObservableObject {
    enum Phase: Equatable {
        case idle
        case queued          // waiting for iPhone reachability
        case thinking        // iPhone acked, model generating
        case streaming       // token deltas arriving
        case answered
        case failed(String)  // human-readable message
    }

    @Published private(set) var status: JarvisStatus = JarvisStatus.loadSnapshot()
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var partialAnswer: String = ""
    @Published private(set) var answer: String = ""
    @Published private(set) var displayText: String = ""
    @Published private(set) var lastModel: String = ""
    @Published private(set) var lastLatencyMs: Int?
    @Published private(set) var lastTTFTMs: Int?
    @Published private(set) var isPhoneReachable: Bool = false
    @Published private(set) var queuedCount: Int = 0

    private var session: WCSession?
    private var activated = false
    private var inFlightID: String?
    private var lastTokenSeq = 0
    private var pendingAsks: [[String: Any]] = []
    private var timeoutTask: Task<Void, Never>?

    /// Watch-side ask timeout; the gateway/model budget is shorter, this
    /// only fires if the iPhone never replies at all.
    private let askTimeoutSeconds: UInt64 = 120

    // MARK: - Session lifecycle

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        self.session = session
        session.activate()
        // Instant status from the last application context, if any.
        let context = session.receivedApplicationContext
        if !context.isEmpty {
            applyStatus(payload: context)
        }
    }

    // MARK: - Asks

    func ask(prompt: String,
             mode: WatchContract.AskMode,
             source: WatchContract.AskSource,
             quickPromptID: String? = nil) {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let id = UUID().uuidString
        let message = WatchMessageFactory.ask(
            id: id, prompt: trimmed, mode: mode,
            source: source, quickPromptID: quickPromptID
        )
        if inFlightID != nil {
            pendingAsks.append(message)
            queuedCount = pendingAsks.count
            return
        }
        dispatch(message, id: id)
    }

    func ask(quickPrompt: QuickPrompt) {
        ask(prompt: quickPrompt.prompt, mode: quickPrompt.mode,
            source: .quickPrompt, quickPromptID: quickPrompt.id)
    }

    func cancelInFlight() {
        guard let id = inFlightID else { return }
        send(WatchMessageFactory.cancel(targetID: id), queueIfUnreachable: false)
        finishWithError(code: .cancelled, message: "Cancelled.")
    }

    func requestStatus() {
        send(WatchMessageFactory.statusRequest(), queueIfUnreachable: false)
    }

    private func dispatch(_ message: [String: Any], id: String) {
        inFlightID = id
        lastTokenSeq = 0
        partialAnswer = ""
        answer = ""
        displayText = ""
        phase = .queued
        startTimeout(for: id)
        send(message, queueIfUnreachable: true)
    }

    private func send(_ message: [String: Any], queueIfUnreachable: Bool) {
        guard let session, activated else {
            if queueIfUnreachable { enqueueForLater(message) }
            return
        }
        if session.isReachable {
            session.sendMessage(message, replyHandler: { [weak self] reply in
                Task { @MainActor in self?.handle(dictionary: reply) }
            }, errorHandler: { [weak self] _ in
                Task { @MainActor in
                    if queueIfUnreachable { self?.enqueueForLater(message) }
                }
            })
        } else if queueIfUnreachable {
            enqueueForLater(message)
        }
    }

    /// FIFO queue delivered by the system when the iPhone is next
    /// reachable / its app next runs. UI stays in `.queued`.
    private func enqueueForLater(_ message: [String: Any]) {
        session?.transferUserInfo(message)
        if phase != .thinking && phase != .streaming {
            phase = .queued
        }
    }

    private func startTimeout(for id: String) {
        timeoutTask?.cancel()
        timeoutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: (self?.askTimeoutSeconds ?? 120) * 1_000_000_000)
            guard !Task.isCancelled, let self, self.inFlightID == id else { return }
            self.finishWithError(code: .timeout,
                                 message: "No reply from iPhone. Check the bridge app.")
        }
    }

    // MARK: - Inbound handling

    private func handle(dictionary: [String: Any]) {
        guard let envelope = WatchEnvelope(dictionary: dictionary) else { return }
        let payload = envelope.payload
        let targetID = payload["target_id"] as? String ?? ""

        switch envelope.type {
        case .ack:
            guard targetID == inFlightID || targetID.isEmpty else { return }
            if let raw = payload["state"] as? String,
               let state = WatchContract.AckState(rawValue: raw),
               state == .thinking || state == .sent {
                phase = .thinking
            }
        case .token:
            guard targetID == inFlightID else { return }
            let seq = payload["seq"] as? Int ?? 0
            guard seq > lastTokenSeq else { return }
            lastTokenSeq = seq
            partialAnswer += payload["text_delta"] as? String ?? ""
            phase = .streaming
        case .answer:
            guard targetID == inFlightID || inFlightID == nil else { return }
            answer = payload["answer"] as? String ?? partialAnswer
            displayText = payload["display_text"] as? String ?? answer
            lastModel = payload["model"] as? String ?? ""
            lastLatencyMs = payload["latency_ms"] as? Int
            lastTTFTMs = payload["ttft_ms"] as? Int
            phase = .answered
            WKInterfaceDevice.current().play(.success)
            completeInFlight()
        case .status:
            applyStatus(payload: payload)
        case .error:
            let code = WatchContract.ErrorCode(
                rawValue: payload["code"] as? String ?? "") ?? .internal
            let message = payload["message"] as? String ?? "Something went wrong."
            if targetID == inFlightID || targetID.isEmpty {
                finishWithError(code: code, message: message)
            }
        case .ask, .statusRequest, .cancel, .ping:
            break // watch never receives these
        }
    }

    private func applyStatus(payload: [String: Any]) {
        // Application context may be the raw status payload or an envelope.
        let body = payload[WatchContract.Key.payload] as? [String: Any] ?? payload
        status = JarvisStatus(payload: body)
        status.saveSnapshot()
    }

    private func finishWithError(code: WatchContract.ErrorCode, message: String) {
        phase = .failed(message)
        WKInterfaceDevice.current().play(.failure)
        completeInFlight()
    }

    private func completeInFlight() {
        timeoutTask?.cancel()
        inFlightID = nil
        guard !pendingAsks.isEmpty else { return }
        let next = pendingAsks.removeFirst()
        queuedCount = pendingAsks.count
        let id = next[WatchContract.Key.id] as? String ?? UUID().uuidString
        dispatch(next, id: id)
    }
}

// MARK: - WCSessionDelegate

extension JarvisWatchModel: WCSessionDelegate {
    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in
            self.activated = activationState == .activated
            self.isPhoneReachable = session.isReachable
            if self.activated {
                self.requestStatus()
            }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.isPhoneReachable = session.isReachable
            if session.isReachable {
                self.requestStatus()
            }
        }
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveMessage message: [String: Any]) {
        Task { @MainActor in self.handle(dictionary: message) }
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveUserInfo userInfo: [String: Any]) {
        Task { @MainActor in self.handle(dictionary: userInfo) }
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in self.applyStatus(payload: applicationContext) }
    }
}
