import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Non-secret settings in SharedPreferences; the bridge token only ever
/// lives in the platform keystore/keychain via flutter_secure_storage.
class SettingsStore {
  static const _kGatewayUrl = 'gateway_url';
  static const _kSystemPrompt = 'system_prompt';
  static const _kVisionPrompt = 'vision_prompt';
  static const _kSessionId = 'session_id';
  static const _kToken = 'bridge_token';

  static const defaultSystemPrompt =
      'You are Jarvis, speaking through Halo glasses. Answer in one or two '
      'short sentences. Plain words, no markdown.';
  static const defaultVisionPrompt =
      'Look at this image and tell me, in one or two short sentences, '
      'what matters most in it.';

  final _secure = const FlutterSecureStorage();

  Future<BridgeSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    var sessionId = prefs.getString(_kSessionId);
    if (sessionId == null || sessionId.isEmpty) {
      sessionId =
          'halo-${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
      await prefs.setString(_kSessionId, sessionId);
    }
    return BridgeSettings(
      gatewayUrl: prefs.getString(_kGatewayUrl) ?? '',
      systemPrompt: prefs.getString(_kSystemPrompt) ?? defaultSystemPrompt,
      visionPrompt: prefs.getString(_kVisionPrompt) ?? defaultVisionPrompt,
      sessionId: sessionId,
      token: await _secure.read(key: _kToken) ?? '',
    );
  }

  Future<void> save(BridgeSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kGatewayUrl, s.gatewayUrl.trim());
    await prefs.setString(_kSystemPrompt, s.systemPrompt);
    await prefs.setString(_kVisionPrompt, s.visionPrompt);
    await _secure.write(key: _kToken, value: s.token.trim());
  }

  /// Store a freshly paired bridge token in secure storage only.
  /// The token is never written to SharedPreferences or logged.
  Future<void> saveToken(String token) =>
      _secure.write(key: _kToken, value: token.trim());
}

class BridgeSettings {
  const BridgeSettings({
    required this.gatewayUrl,
    required this.systemPrompt,
    required this.visionPrompt,
    required this.sessionId,
    required this.token,
  });

  final String gatewayUrl;
  final String systemPrompt;
  final String visionPrompt;
  final String sessionId;
  final String token;

  bool get isConfigured => gatewayUrl.trim().isNotEmpty;
}
