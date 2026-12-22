import Foundation

/// One-tap asks. `look` is a vision ask: the iPhone triggers a Halo photo
/// capture, then sends it to the Acer gateway. The iPhone may substitute
/// its configured prompt text for a known `id`.
struct QuickPrompt: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    let prompt: String
    let mode: WatchContract.AskMode

    static let all: [QuickPrompt] = [
        QuickPrompt(
            id: "status",
            title: "Status",
            systemImage: "waveform.path.ecg",
            prompt: "Give me a one-sentence Jarvis status report.",
            mode: .text
        ),
        QuickPrompt(
            id: "look",
            title: "What am I looking at?",
            systemImage: "eye",
            prompt: "What am I looking at? Answer briefly.",
            mode: .vision
        ),
        QuickPrompt(
            id: "security-plus",
            title: "Security+ drill",
            systemImage: "shield.lefthalf.filled",
            prompt: "Ask me one Security+ exam-style question. Do not reveal the answer yet.",
            mode: .text
        ),
        QuickPrompt(
            id: "stack",
            title: "Stack status",
            systemImage: "server.rack",
            prompt: "Report the Bitcoin stack status briefly: Tor, Core, LND, Docker.",
            mode: .text
        ),
    ]
}
