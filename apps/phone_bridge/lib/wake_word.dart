/// "Hey Jarvis" wake word — on-device, privacy-first.
///
/// Design (docs/WAKE-WORD.md): no cloud, no always-uploaded audio,
/// no downloaded wake model. v1 listens only while the app is
/// foregrounded (or Halo click / Watch tap armed it) and matches the
/// phrase in on-device speech-recognizer partials. Audio never leaves
/// the phone before the wake phrase; after it, only the ask goes to
/// the Acer gateway over Tailscale, exactly like a typed ask.
///
/// This file is the pure state machine + phrase matcher so it can be
/// unit-tested without a microphone. The platform glue (speech_to_text
/// partials on iPhone/iPad, dictation on Watch, long-click on Halo)
/// feeds transcripts into [WakeWordDetector.feed].
library;

enum WakeState { idle, armed, listening, triggered, cooldown }

class WakeWordDetector {
  /// Accepted wake phrases (lowercase). Hindi/Gujarati transliteration
  /// variants included; HUD font is Latin, so transliteration is the
  /// honest path until font support lands.
  static const List<String> phrases = [
    'hey jarvis',
    'hi jarvis',
    'ok jarvis',
    'jarvis suno', // Hindi: "Jarvis, listen"
    'jarvis sambhal', // Gujarati transliteration: "Jarvis, listen"
  ];

  final Duration cooldown;
  WakeState _state = WakeState.idle;
  DateTime _cooldownUntil = DateTime.fromMillisecondsSinceEpoch(0);

  WakeWordDetector({this.cooldown = const Duration(seconds: 3)});

  WakeState get state => _state;

  /// Arm from Halo long-click, Watch tap, or app foreground toggle.
  void arm() {
    if (_state == WakeState.idle) _state = WakeState.armed;
  }

  void disarm() => _state = WakeState.idle;

  /// Feed an on-device recognizer partial/final transcript.
  /// Returns the ask text after the wake phrase when triggered
  /// ('' when the phrase stands alone — caller starts dictation),
  /// or null when no wake phrase is present.
  String? feed(String transcript, {DateTime? now}) {
    if (_state == WakeState.idle) return null;
    final at = now ?? DateTime.now();
    if (_state == WakeState.cooldown && at.isBefore(_cooldownUntil)) {
      return null;
    }
    final text = transcript.toLowerCase().trim();
    for (final phrase in phrases) {
      final i = text.indexOf(phrase);
      if (i >= 0) {
        _state = WakeState.cooldown;
        _cooldownUntil = at.add(cooldown);
        return text.substring(i + phrase.length).trim();
      }
    }
    _state = WakeState.listening;
    return null;
  }

  /// Pure matcher for tests / Watch / Halo transcript paths.
  static bool containsWakePhrase(String transcript) {
    final text = transcript.toLowerCase();
    return phrases.any(text.contains);
  }
}
