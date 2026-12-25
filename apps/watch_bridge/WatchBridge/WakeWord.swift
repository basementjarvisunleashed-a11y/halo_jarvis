import Foundation

/// "Hey Jarvis" on the wrist — design in docs/WAKE-WORD.md.
///
/// The watch has no always-on microphone path we control and holds
/// no token/network/BLE. Wake on Watch is therefore explicit:
/// tap / complication / dictation field, then the phrase is matched
/// in the dictation transcript before the ask routes via iPhone.
/// Same phrase list as apps/phone_bridge/lib/wake_word.dart.
enum WakeWord {
    static let phrases = [
        "hey jarvis",
        "hi jarvis",
        "ok jarvis",
        "jarvis suno",
        "jarvis sambhal",
    ]

    /// Returns the ask text after the wake phrase, or nil.
    static func askAfterWakePhrase(in transcript: String) -> String? {
        let text = transcript.lowercased()
        for phrase in phrases {
            if let range = text.range(of: phrase) {
                return String(text[range.upperBound...])
                    .trimmingCharacters(in: .whitespaces)
            }
        }
        return nil
    }
}
