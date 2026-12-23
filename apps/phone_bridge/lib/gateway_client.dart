import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Client for the Acer-side Halo gateway (reached over Tailscale).
///
/// Contract:
///   GET  /health
///   GET  /v1/halo/status
///   POST /v1/halo/photo       raw JPEG/PNG bytes -> {photo_id, sha256}
///   POST /v1/halo/ask         {prompt, photo_id? | image_base64?, mode, session_id}
///        -> {answer, display_text, model, latency_ms, ttft_ms?, request_id, mode?}
///   POST /v1/halo/ask/stream  same body, text/event-stream SSE:
///        event: token / data: {"text":"..."}
///        event: done  / data: {answer, display_text, model, latency_ms,
///                              ttft_ms, request_id, mode}
///        event: error / data: {"error":"..."}
///   POST /v1/halo/pair        {code} -> {bridge_token, paired:true}
///        Single-use code per gateway restart; 401 = invalid code,
///        403 = pairing closed (already paired / window shut).
/// All calls except pairing carry `Authorization: Bearer <bridge token>`.
/// Pairing deliberately sends no token: it is how the phone earns one.
///
/// Latency: pass a long-lived [http.Client] from app state so TCP/TLS
/// connections to the gateway are reused (keep-alive) across asks instead
/// of paying a fresh Tailscale + TLS handshake per question. This client
/// never closes an injected client; [close] only closes one it created.
class GatewayClient {
  GatewayClient({required this.baseUrl, required this.token, http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  /// e.g. https://hgx.<tailnet>.ts.net:8443 (Tailscale Serve) or
  /// http://100.x.y.z:8765 inside the tailnet.
  final String baseUrl;
  final String token;
  final http.Client _client;
  final bool _ownsClient;

  static const _timeout = Duration(seconds: 90);
  static const _firstByteTimeout = Duration(seconds: 30);

  Uri _uri(String path) {
    final base = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base$path');
  }

  // Connection reuse: keep-alive + gzip responses. Request bodies are NOT
  // gzipped by decision: payload is base64 JPEG (incompressible, +33%
  // already) and the gateway has no request-decode path; compression
  // would burn phone CPU for ~0 bytes. See docs/latency-layers-transport.md.
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Connection': 'keep-alive',
        'Accept-Encoding': 'gzip',
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Map<String, dynamic> _body({
    required String prompt,
    required String mode,
    required String sessionId,
    Uint8List? imageBytes,
    String? photoId,
  }) =>
      <String, dynamic>{
        'prompt': prompt,
        'mode': mode,
        'session_id': sessionId,
        if (photoId != null) 'photo_id': photoId,
        if (photoId == null && imageBytes != null)
          'image_base64': base64Encode(imageBytes),
      };

  /// Binary photo upload (MuseLink-extracted): raw bytes, no base64
  /// (+33%) on the hot path. Returns photo_id for the ask body.
  Future<String> uploadPhotoBinary(Uint8List imageBytes) async {
    final res = await _client
        .post(_uri('/v1/halo/photo'),
            headers: {..._headers, 'Content-Type': 'image/jpeg'},
            body: imageBytes)
        .timeout(_firstByteTimeout);
    final json = _decode(res);
    final photoId = (json['photo_id'] ?? '').toString();
    if (photoId.isEmpty) {
      throw GatewayException(res.statusCode, 'photo upload returned no photo_id');
    }
    return photoId;
  }

  Future<Map<String, dynamic>> health() async {
    final res = await _client
        .get(_uri('/health'), headers: _headers)
        .timeout(const Duration(seconds: 10));
    return _decode(res);
  }

  Future<Map<String, dynamic>> status() async {
    final res = await _client
        .get(_uri('/v1/halo/status'), headers: _headers)
        .timeout(const Duration(seconds: 10));
    return _decode(res);
  }

  /// Exchange a single-use pairing code for the bridge token.
  ///
  /// Returns the token; the caller must store it in secure storage
  /// (SettingsStore) and never log it. Throws [PairingException] with a
  /// user-ready message: 401 invalid code, 403 pairing closed.
  Future<String> pair(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      throw PairingException(400, 'Enter the pairing code first.');
    }
    final http.Response res;
    try {
      res = await _client
          .post(
            _uri('/v1/halo/pair'),
            // No Authorization header: pairing is pre-token by design.
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'code': trimmed}),
          )
          .timeout(const Duration(seconds: 15));
    } on GatewayException {
      rethrow;
    } catch (e) {
      throw PairingException(0, 'Could not reach the gateway to pair: $e');
    }
    Map<String, dynamic> json = {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (_) {
      // non-JSON body: fall through to status handling
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final detail = (json['error'] ?? json['detail'] ?? '').toString();
      throw PairingException(res.statusCode, detail);
    }
    final token = (json['bridge_token'] ?? '').toString().trim();
    if (json['paired'] != true || token.isEmpty) {
      throw PairingException(
          res.statusCode, 'Gateway reply did not include a bridge token.');
    }
    return token;
  }

  /// Fire-and-forget connection warm-up: establishes/reuses the keep-alive
  /// connection so the first real ask skips handshake latency. Errors are
  /// swallowed; the real ask surfaces them properly.
  /// DNS + TLS + Tailscale path warmup. One /health round trip resolves
  /// MagicDNS, completes the TLS handshake, and parks a keep-alive
  /// connection in the shared client pool, so the first ask pays none of
  /// it. Call on app launch, settings save, and Halo connect.
  Future<void> warmUp() async {
    try {
      await health();
      _lastWarmUp = DateTime.now();
    } catch (_) {
      // best effort only
    }
  }

  DateTime? _lastWarmUp;

  /// True when a warmup landed recently enough that the pooled
  /// connection is likely still alive (server keep-alive window).
  bool get connectionWarm =>
      _lastWarmUp != null &&
      DateTime.now().difference(_lastWarmUp!) < const Duration(seconds: 55);

  /// Non-streaming ask with one retry on transport failure. Safe: no
  /// answer was received, so no duplicate speech/HUD state can occur.
  /// HTTP errors (4xx/5xx) are never retried.
  Future<HaloAnswer> ask({
    required String prompt,
    required String mode,
    required String sessionId,
    Uint8List? imageBytes,
  }) async {
    try {
      return await _askOnce(
          prompt: prompt, mode: mode, sessionId: sessionId, imageBytes: imageBytes);
    } on GatewayException {
      rethrow;
    } catch (_) {
      return _askOnce(
          prompt: prompt, mode: mode, sessionId: sessionId, imageBytes: imageBytes);
    }
  }

  Future<HaloAnswer> _askOnce({
    required String prompt,
    required String mode, // text | vision | voice
    required String sessionId,
    Uint8List? imageBytes,
  }) async {
    final res = await _client
        .post(
          _uri('/v1/halo/ask'),
          headers: _headers,
          body: jsonEncode(_body(
            prompt: prompt,
            mode: mode,
            sessionId: sessionId,
            imageBytes: imageBytes,
          )),
        )
        .timeout(_timeout);
    return HaloAnswer.fromJson(_decode(res));
  }

  /// Streaming ask. Emits [HaloTokenEvent]s as tokens arrive, then one
  /// [HaloDoneEvent]. Throws [GatewayException] on HTTP/SSE error so the
  /// caller can fall back to [ask] when no token was received yet.
  /// Cancelling the subscription aborts the HTTP response stream.
  /// Streaming ask with one retry ONLY before the first token. After a
  /// token, retrying would duplicate speech, so errors propagate.
  Stream<HaloStreamEvent> askStream({
    required String prompt,
    required String mode,
    required String sessionId,
    Uint8List? imageBytes,
  }) async* {
    var sawToken = false;
    try {
      await for (final e in _askStreamOnce(
          prompt: prompt, mode: mode, sessionId: sessionId, imageBytes: imageBytes)) {
        if (e is HaloTokenEvent) sawToken = true;
        yield e;
      }
    } catch (_) {
      if (sawToken) rethrow;
      yield* _askStreamOnce(
          prompt: prompt, mode: mode, sessionId: sessionId, imageBytes: imageBytes);
    }
  }

  Stream<HaloStreamEvent> _askStreamOnce({
    required String prompt,
    required String mode,
    required String sessionId,
    Uint8List? imageBytes,
  }) async* {
    final request = http.Request('POST', _uri('/v1/halo/ask/stream'))
      ..headers.addAll({..._headers, 'Accept': 'text/event-stream'})
      ..body = jsonEncode(_body(
        prompt: prompt,
        mode: mode,
        sessionId: sessionId,
        imageBytes: imageBytes,
      ));
    final streamed = await _client.send(request).timeout(_firstByteTimeout);
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      final body = await streamed.stream.bytesToString();
      throw GatewayException(streamed.statusCode, _errorDetail(body));
    }

    var eventName = 'message';
    final dataLines = <String>[];
    var sawDone = false;

    HaloStreamEvent? dispatch() {
      if (dataLines.isEmpty) return null;
      final raw = dataLines.join('\n');
      dataLines.clear();
      Map<String, dynamic> json;
      try {
        final decoded = jsonDecode(raw);
        json = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
      } catch (_) {
        return null; // ignore malformed/keepalive frames
      }
      switch (eventName) {
        case 'token':
          final text = (json['text'] ?? '').toString();
          return text.isEmpty ? null : HaloTokenEvent(text);
        case 'done':
          sawDone = true;
          return HaloDoneEvent(HaloAnswer.fromJson(json));
        case 'error':
          throw GatewayException(
              502, (json['error'] ?? 'stream error').toString());
        default:
          return null;
      }
    }

    await for (final line in streamed.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(_timeout)) {
      if (line.isEmpty) {
        final event = dispatch();
        eventName = 'message';
        if (event != null) yield event;
        if (sawDone) return;
      } else if (line.startsWith('event:')) {
        eventName = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
      // ':' comment/keepalive lines are ignored.
    }
    // Flush a final frame that arrived without a trailing blank line.
    final tail = dispatch();
    if (tail != null) yield tail;
    if (!sawDone) {
      throw GatewayException(502, 'Stream ended before done event.');
    }
  }

  String _errorDetail(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] != null) {
        return decoded['error'].toString();
      }
    } catch (_) {}
    return body.isEmpty ? 'empty error body' : body;
  }

  Map<String, dynamic> _decode(http.Response res) {
    Map<String, dynamic> json = {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (_) {
      // non-JSON body: fall through to status handling
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final detail = json['error'] ?? json['detail'] ?? res.body;
      throw GatewayException(res.statusCode, detail.toString());
    }
    return json;
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}

sealed class HaloStreamEvent {
  const HaloStreamEvent();
}

class HaloTokenEvent extends HaloStreamEvent {
  const HaloTokenEvent(this.text);
  final String text;
}

class HaloDoneEvent extends HaloStreamEvent {
  const HaloDoneEvent(this.answer);
  final HaloAnswer answer;
}

class HaloAnswer {
  const HaloAnswer({
    required this.answer,
    required this.displayText,
    required this.model,
    required this.latencyMs,
    required this.requestId,
    this.ttftMs = 0,
    this.mode = '',
  });

  factory HaloAnswer.fromJson(Map<String, dynamic> json) => HaloAnswer(
        answer: (json['answer'] ?? '').toString(),
        displayText: (json['display_text'] ?? json['answer'] ?? '').toString(),
        model: (json['model'] ?? '').toString(),
        latencyMs: (json['latency_ms'] as num?)?.toInt() ?? 0,
        ttftMs: (json['ttft_ms'] as num?)?.toInt() ?? 0,
        requestId: (json['request_id'] ?? '').toString(),
        mode: (json['mode'] ?? '').toString(),
      );

  final String answer;
  final String displayText;
  final String model;
  final int latencyMs;

  /// Time to first token (streaming only; 0 when not reported).
  final int ttftMs;
  final String requestId;
  final String mode;
}

class GatewayException implements Exception {
  GatewayException(this.statusCode, this.message);
  final int statusCode;
  final String message;

  @override
  String toString() {
    if (statusCode == 401 || statusCode == 403) {
      return 'Gateway rejected the bridge token ($statusCode). Check Settings.';
    }
    return 'Gateway error $statusCode: $message';
  }
}

/// Pairing failure with a message safe to show verbatim in Settings.
/// 401/403 here mean something different from token rejection, so this
/// overrides [GatewayException.toString] rather than reusing it.
class PairingException extends GatewayException {
  PairingException(super.statusCode, super.message);

  @override
  String toString() {
    switch (statusCode) {
      case 400:
        return message;
      case 401:
        return 'Pairing code not accepted (401). Codes are single-use: '
            'check the code on the Acer and try the current one.';
      case 403:
        return 'Pairing is closed on the gateway (403). Restart the Acer '
            'gateway to open a new pairing window, then pair again.';
      case 0:
        return message;
      default:
        return 'Pairing failed ($statusCode)'
            '${message.isEmpty ? '' : ': $message'}';
    }
  }
}
