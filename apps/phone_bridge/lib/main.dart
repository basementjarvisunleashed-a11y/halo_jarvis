import 'dart:async';
import 'dart:typed_data';

import 'package:brilliant_msg/rx/click.dart';
import 'package:brilliant_msg/tx/plain_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:simple_brilliant_app/brilliant_vision_app.dart';
import 'package:simple_brilliant_app/simple_brilliant_app.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'gateway_client.dart';
import 'image_optimizer.dart';
import 'hud_pager.dart';
import 'settings_store.dart';
import 'tools_screen.dart';
import 'watch_bridge.dart';

void main() => runApp(const HaloJarvisApp());

final _log = Logger('HaloJarvis');

class HaloJarvisApp extends StatefulWidget {
  const HaloJarvisApp({super.key});

  @override
  State<HaloJarvisApp> createState() => _HaloJarvisAppState();
}

/// SimpleFrameAppState = BLE lifecycle (scan/connect/upload Lua/start).
/// BrilliantVisionAppState = capture() + Halo click / Frame tap routing.
/// This class adds: gateway asks, HUD paging, phone voice in, phone TTS out.
class _HaloJarvisAppState extends State<HaloJarvisApp>
    with SimpleFrameAppState, BrilliantVisionAppState {
  final _store = SettingsStore();
  final _pager = HudPager();
  final _tts = FlutterTts();
  final _speech = SpeechToText();

  final _urlCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  final _pairCodeCtrl = TextEditingController();
  final _systemPromptCtrl = TextEditingController();
  final _visionPromptCtrl = TextEditingController();
  final _askCtrl = TextEditingController();

  BridgeSettings? _settings;
  String _gatewayStatus = 'Gateway: not checked';
  bool _pairing = false;
  String _pairStatus = '';
  bool? _pairSucceeded; // null = no attempt yet / in flight
  String _answer = '';
  String _meta = '';
  String _error = '';
  Uint8List? _lastPhoto;
  bool _busy = false;
  bool _listening = false;
  bool _speechReady = false;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;

  // Latency: one long-lived HTTP client for the whole app session so
  // gateway connections are reused (keep-alive) across asks. The
  // GatewayClient wrapper is cached and only rebuilt when URL/token change.
  final http.Client _httpClient = http.Client();
  GatewayClient? _cachedClient;
  String _cachedClientKey = '';

  // In-flight ask control: generation guards stale stream callbacks after
  // cancel; the subscription lets Cancel abort the HTTP stream at once.
  StreamSubscription<HaloStreamEvent>? _askSub;
  Completer<void>? _askDone;
  int _askGeneration = 0;

  // Apple Watch companion (protocol/watch-connectivity.md v1). The watch
  // never holds the token or talks BLE; asks route through _ask below.
  final _watch = WatchBridge();
  StreamSubscription<Map<String, dynamic>>? _watchSub;
  String? _activeWatchAskId;
  Future<void> Function()? _pendingWatchAsk;
  Future<void> _ttsQueue = Future<void>.value();
  // Bumped on every new ask/cancel so queued utterances from a stale
  // answer can never speak over the current one.
  int _ttsGeneration = 0;

  _HaloJarvisAppState() {
    Logger.root.level = Level.INFO;
    Logger.root.onRecord.listen((r) {
      debugPrint('${r.level.name}: [${r.loggerName}] ${r.message}');
    });
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final s = await _store.load();
    if (!mounted) return;
    setState(() {
      _settings = s;
      _urlCtrl.text = s.gatewayUrl;
      _tokenCtrl.text = s.token;
      _systemPromptCtrl.text = s.systemPrompt;
      _visionPromptCtrl.text = s.visionPrompt;
    });
    await _tts.setLanguage('en-GB');
    await _tts.setSpeechRate(0.55); // epic-speed: slightly faster speech
    // Sentence-queue TTS: speak() completes per utterance so queued
    // sentences play in order while the rest of the answer streams in.
    await _tts.awaitSpeakCompletion(true);
    // Pre-warm the speech engine at launch: first real utterance then
    // skips synthesizer/voice cold-start (est. 200-400ms saved).
    unawaited(() async {
      try {
        await _tts.speak(' ');
        await _tts.stop();
      } catch (_) {}
    }());
    _speechReady = await _speech.initialize(
      onError: (e) => _setError('Speech input: ${e.errorMsg}'),
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) setState(() => _listening = false);
        }
      },
    );
    _watchSub = _watch.incoming.listen(
      _handleWatchEnvelope,
      onError: (_) {}, // no watch handler (Android/tests): optional surface
    );
    unawaited(_watch.activate());
    // Warm the gateway connection in parallel with BLE connect so the
    // first ask does not pay Tailscale/TLS handshake latency.
    if (s.gatewayUrl.trim().isNotEmpty) {
      unawaited(_client().warmUp());
    }
    // Connect to Halo and upload/start the HUD app; run() hooks clicks.
    await tryScanAndConnectAndStart(andRun: true);
    _watchForDisconnect();
  }

  @override
  void dispose() {
    _askGeneration++;
    _askSub?.cancel();
    _watchSub?.cancel();
    _httpClient.close();
    _reconnectTimer?.cancel();
    _urlCtrl.dispose();
    _tokenCtrl.dispose();
    _pairCodeCtrl.dispose();
    _systemPromptCtrl.dispose();
    _visionPromptCtrl.dispose();
    _askCtrl.dispose();
    super.dispose();
  }

  // ---- BrilliantVisionAppState hooks -------------------------------------

  @override
  Future<void> onRun() async {
    _reconnectAttempts = 0;
    await _showHud('Jarvis ready\nLong-click: photo ask\nClick: next page\n2-click: prev page');
  }

  @override
  Future<void> onCancel() async {
    _pager.clear();
  }

  @override
  Future<void> onTap(int taps) async {
    // Frame fallback: 1 next, 2 prev, 3 photo.
    if (taps == 1) await _page(forward: true);
    if (taps == 2) await _page(forward: false);
    if (taps >= 3) await _photoAsk();
  }

  @override
  Future<void> onClick(ClickType type) async {
    switch (type) {
      case ClickType.single:
        await _page(forward: true);
      case ClickType.double:
        await _page(forward: false);
      case ClickType.long:
        await _photoAsk();
    }
  }

  // ---- reconnect ----------------------------------------------------------
  // The SDK exposes scanOrReconnectFrame(); we retry with backoff while the
  // app is in the foreground. iOS background BLE is best-effort only (see
  // docs/phone-bridge.md) — this is not a guarantee of an always-on link.

  void _watchForDisconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!mounted || _busy) return;
      if (currentState == ApplicationState.disconnected &&
          _reconnectAttempts < 12) {
        _reconnectAttempts++;
        _log.info('Reconnect attempt $_reconnectAttempts');
        await tryScanAndConnectAndStart(andRun: true);
      }
    });
  }

  // ---- gateway ------------------------------------------------------------

  GatewayClient _client() {
    final url = _urlCtrl.text.trim();
    final token = _tokenCtrl.text.trim();
    final key = '$url|$token';
    if (_cachedClient == null || _cachedClientKey != key) {
      _cachedClient = GatewayClient(
        baseUrl: url,
        token: token,
        client: _httpClient,
      );
      _cachedClientKey = key;
    }
    return _cachedClient!;
  }

  Future<void> _saveSettings() async {
    final s = BridgeSettings(
      gatewayUrl: _urlCtrl.text,
      systemPrompt: _systemPromptCtrl.text,
      visionPrompt: _visionPromptCtrl.text,
      sessionId: _settings?.sessionId ?? 'halo-session',
      token: _tokenCtrl.text,
    );
    await _store.save(s);
    if (mounted) setState(() => _settings = s);
  }

  Future<void> _checkGateway() async {
    await _saveSettings();
    setState(() => _gatewayStatus = 'Gateway: checking...');
    final client = _client();
    try {
      final health = await client.health();
      final status = await client.status();
      if (!mounted) return;
      setState(() {
        _gatewayStatus =
            'Gateway: OK  health=$health  status=$status';
        _error = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _gatewayStatus = 'Gateway: unreachable';
        _error = _friendlyError(e);
      });
    }
  }

  /// Pair this phone with the Acer gateway: exchange the single-use
  /// code shown on the Acer for the bridge token and store that token
  /// in secure storage. Neither code nor token is ever logged.
  Future<void> _pair() async {
    if (_pairing) return;
    final url = _urlCtrl.text.trim();
    final code = _pairCodeCtrl.text.trim();
    if (url.isEmpty) {
      setState(() {
        _pairSucceeded = false;
        _pairStatus = 'Set the gateway base URL above first, then pair.';
      });
      return;
    }
    if (code.isEmpty) {
      setState(() {
        _pairSucceeded = false;
        _pairStatus = 'Enter the pairing code shown on the Acer first.';
      });
      return;
    }
    setState(() {
      _pairing = true;
      _pairSucceeded = null;
      _pairStatus = 'Pairing with gateway...';
    });
    try {
      // Fresh wrapper with no token: pairing is pre-token by design.
      // Reuses the session HTTP client for keep-alive.
      final pairingClient = GatewayClient(
        baseUrl: url,
        token: '',
        client: _httpClient,
      );
      final token = await pairingClient.pair(code);
      await _store.saveToken(token);
      if (!mounted) return;
      setState(() {
        _tokenCtrl.text = token;
        _pairCodeCtrl.clear();
        _pairSucceeded = true;
        _pairStatus =
            'Paired. Bridge token saved in secure storage. Tap Check gateway to verify.';
        _error = '';
      });
      // Persist the URL/prompts alongside the new token, then warm up.
      await _saveSettings();
      unawaited(_client().warmUp());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pairSucceeded = false;
        _pairStatus = e is PairingException
            ? e.toString()
            : 'Pairing failed: ${_friendlyError(e)}';
      });
    } finally {
      if (mounted) setState(() => _pairing = false);
    }
  }

  /// Streaming ask with latency shaving:
  /// - HUD "Jarvis thinking..." is shown before any network/save work.
  /// - Tokens render to phone/HUD throttled to 60ms (coalesced, trailing
  ///   render scheduled) or sentence ends.
  /// - TTS starts on the first clause of >=6 words, then per sentence.
  /// - Cancel aborts the stream; a stream failure before any token
  ///   falls back to the non-streaming ask (no duplicate speech).
  Future<void> _ask({
    required String prompt,
    required String mode,
    Uint8List? imageBytes,
    void Function(String delta)? onTokenDelta,
    void Function(HaloAnswer answer)? onAnswer,
    void Function(String code, String message)? onAskError,
  }) async {
    if (_busy) return;
    if (_urlCtrl.text.trim().isEmpty) {
      _setError('Set the gateway URL in Settings first (Tailscale name or IP).');
      onAskError?.call(
          'gateway_unreachable', 'Gateway URL not set on iPhone.');
      await _showHud('No gateway set\nOpen phone Settings');
      return;
    }
    final generation = ++_askGeneration;
    setState(() {
      _busy = true;
      _error = '';
      _answer = '';
      _meta = '';
    });
    // Immediate feedback before save/network: perceived latency starts here.
    unawaited(_showHud('Jarvis thinking...'));
    // New ask kills any stale speech queue from the previous answer.
    _ttsGeneration++;
    await _tts.stop();
    _ttsQueue = Future<void>.value();
    await _saveSettings();
    if (!mounted || generation != _askGeneration) return;

    final client = _client();
    final fullPrompt = mode == 'vision'
        ? prompt
        : '${_systemPromptCtrl.text.trim()}\n\nUser: $prompt';
    final sessionId = _settings?.sessionId ?? 'halo-session';
    final uploadBytes =
        imageBytes == null
          ? null
          : await optimizeImageForUpload(imageBytes,
              policy: mode == 'rea'
                  ? CapturePolicy.reaOcr
                  : CapturePolicy.general);
    if (!mounted || generation != _askGeneration) return;

    var streamed = '';
    var ttsBuffer = '';
    var tokenCount = 0;
    var spokeAnything = false;
    final hudClock = Stopwatch()..start();
    var lastHudMs = -1000;

    final ttsGen = _ttsGeneration;
    void queueSpeech(String sentence) {
      final text = sentence.trim();
      if (text.isEmpty) return;
      spokeAnything = true;
      _ttsQueue = _ttsQueue.then((_) async {
        if (generation != _askGeneration || ttsGen != _ttsGeneration) return;
        await _tts.speak(text);
      });
    }

    // First speech starts at the first clause of >=6 words (comma /
    // semicolon / colon / dash boundary), not the full sentence: at
    // ~10 tok/s decode that shaves an estimated 0.5-2s to first audio.
    // Later speech drains per complete sentence to avoid choppiness.
    void drainSentences({bool flush = false}) {
      if (!spokeAnything && !flush) {
        final clause =
            RegExp(r"""^[^.!?,;:]+[,;:—-]\s*""").matchAsPrefix(ttsBuffer);
        if (clause != null &&
            clause.group(0)!.trim().split(RegExp(r'\s+')).length >= 6) {
          queueSpeech(clause.group(0)!);
          ttsBuffer = ttsBuffer.substring(clause.end);
        }
      }
      final pattern = RegExp(r"""[^.!?]+[.!?]+["')\]]*\s*""");
      var match = pattern.matchAsPrefix(ttsBuffer);
      while (match != null) {
        queueSpeech(match.group(0)!);
        ttsBuffer = ttsBuffer.substring(match.end);
        match = pattern.matchAsPrefix(ttsBuffer);
      }
      if (flush && ttsBuffer.trim().isNotEmpty) {
        queueSpeech(ttsBuffer);
        ttsBuffer = '';
      }
    }

    Timer? hudTimer;
    Future<void> renderStream({required bool force}) async {
      final nowMs = hudClock.elapsedMilliseconds;
      final sentenceBoundary =
          streamed.trimRight().endsWith('.') ||
              streamed.trimRight().endsWith('!') ||
              streamed.trimRight().endsWith('?');
      if (!force && !sentenceBoundary && nowMs - lastHudMs < 60) {
        // Coalesce: one trailing render with the latest text, so a
        // paused stream never leaves the HUD stale.
        hudTimer ??= Timer(
          Duration(milliseconds: 60 - (nowMs - lastHudMs)),
          () {
            hudTimer = null;
            if (generation == _askGeneration) {
              unawaited(renderStream(force: true));
            }
          },
        );
        return;
      }
      hudTimer?.cancel();
      hudTimer = null;
      lastHudMs = nowMs;
      if (mounted) setState(() => _answer = streamed);
      _pager.updateStreamingText(streamed);
      await _showHud(_pager.currentPageText());
    }

    Future<void> finishWith(HaloAnswer res, {bool fallback = false}) async {
      if (!mounted || generation != _askGeneration) return;
      hudTimer?.cancel();
      hudTimer = null;
      // Speak any tail the stream had not delivered yet, without repeats.
      if (res.answer.startsWith(streamed) && res.answer.length > streamed.length) {
        ttsBuffer += res.answer.substring(streamed.length);
      } else if (!spokeAnything && ttsBuffer.trim().isEmpty) {
        ttsBuffer = res.answer;
      }
      drainSentences(flush: true);
      setState(() {
        _answer = res.answer;
        _meta = [
          res.model,
          if (res.ttftMs > 0) 'ttft ${res.ttftMs}ms',
          '${res.latencyMs}ms',
          if (fallback) 'stream fallback',
          res.requestId,
        ].where((e) => e.trim().isNotEmpty).join('  ');
      });
      _pager.setText(
          res.displayText.isNotEmpty ? res.displayText : res.answer);
      await _showHud(_pager.currentPageText());
      onAnswer?.call(res);
    }

    final done = Completer<void>();
    _askDone = done;
    _askSub = client
        .askStream(
          prompt: fullPrompt,
          mode: mode,
          sessionId: sessionId,
          imageBytes: uploadBytes,
        )
        .listen(
      (event) async {
        if (generation != _askGeneration) return;
        switch (event) {
          case HaloTokenEvent(:final text):
            tokenCount++;
            onTokenDelta?.call(text);
            streamed += text;
            ttsBuffer += text;
            drainSentences();
            await renderStream(force: false);
          case HaloDoneEvent(:final answer):
            await finishWith(answer);
            if (!done.isCompleted) done.complete();
        }
      },
      onError: (Object e) async {
        if (generation != _askGeneration) {
          if (!done.isCompleted) done.complete();
          return;
        }
        // Fallback only when nothing was shown/spoken yet: retrying after
        // partial tokens would duplicate speech and HUD text.
        if (tokenCount == 0 && !spokeAnything) {
          _log.info('Stream failed before first token, falling back: $e');
          try {
            final res = await client.ask(
              prompt: fullPrompt,
              mode: mode,
              sessionId: sessionId,
              imageBytes: uploadBytes,
            );
            await finishWith(res, fallback: true);
          } catch (fallbackError) {
            _setError(_friendlyError(fallbackError));
            onAskError?.call(
                _errorCodeFor(fallbackError), _friendlyError(fallbackError));
            await _showHud('Gateway error\nSee phone');
          }
        } else {
          _setError('Stream interrupted: ${_friendlyError(e)}');
          onAskError?.call(_errorCodeFor(e), _friendlyError(e));
          await renderStream(force: true);
        }
        if (!done.isCompleted) done.complete();
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
      cancelOnError: true,
    );
    await done.future;
    _askSub = null;
    _askDone = null;
    if (mounted && generation == _askGeneration) {
      setState(() => _busy = false);
    }
  }

  /// Cancel the in-flight ask: abort the HTTP stream, stop speech, and
  /// invalidate any late callbacks via the generation counter.
  Future<void> _cancelAsk() async {
    if (!_busy) return;
    _askGeneration++;
    await _askSub?.cancel();
    _askSub = null;
    if (_askDone != null && !_askDone!.isCompleted) _askDone!.complete();
    _ttsGeneration++;
    await _tts.stop();
    _ttsQueue = Future<void>.value();
    if (mounted) setState(() => _busy = false);
    await _showHud('Cancelled');
  }

  String _errorCodeFor(Object e) {
    if (e is GatewayException) {
      if (e.statusCode == 401 || e.statusCode == 403) return 'gateway_auth';
      if (e.statusCode == 502 || e.statusCode == 503) {
        return 'model_unavailable';
      }
    }
    final text = e.toString();
    if (text.contains('TimeoutException')) return 'timeout';
    if (text.contains('SocketException')) return 'gateway_unreachable';
    return 'internal';
  }

  // ---- Apple Watch router (watch-connectivity.md v1) ----------------------

  Future<void> _handleWatchEnvelope(Map<String, dynamic> envelope) async {
    final type = envelope['type']?.toString() ?? '';
    final id = envelope['id']?.toString() ?? '';
    final via = envelope['_via']?.toString() ?? 'message';
    final version = (envelope['v'] as num?)?.toInt() ?? 1;
    final payload = envelope['payload'] is Map
        ? Map<String, dynamic>.from(envelope['payload'] as Map)
        : <String, dynamic>{};

    if (type == '_session') {
      if (payload['reachable'] == true) await _sendWatchStatus();
      return;
    }
    if (version > WatchBridge.supportedVersion) {
      // Swift already replied on the reachable path; queued asks need this.
      if (via == 'userInfo') {
        await _watch.error(id, 'unsupported_version',
            'Watch contract v$version is newer than iPhone v1.');
      }
      return;
    }
    switch (type) {
      case 'ping':
        if (via == 'userInfo') await _watch.ack(id, 'pong');
      case 'status_request':
        await _sendWatchStatus();
      case 'cancel':
        final target = payload['target_id']?.toString() ?? '';
        if (target == _activeWatchAskId) await _cancelAsk();
        await _watch.error(target, 'cancelled', 'Ask cancelled.');
      case 'ask':
        await _handleWatchAsk(id, via, payload);
      default:
        break; // unknown types ignored per contract
    }
  }

  Future<void> _handleWatchAsk(
      String id, String via, Map<String, dynamic> payload) async {
    var mode = payload['mode']?.toString() ?? 'text';
    var prompt = payload['prompt']?.toString().trim() ?? '';
    switch (payload['quick_prompt_id']?.toString()) {
      case 'look':
        mode = 'vision';
        if (prompt.isEmpty) prompt = _visionPromptCtrl.text.trim();
      case 'status':
        if (prompt.isEmpty) {
          prompt = 'Give me a one-sentence Jarvis status report.';
        }
      case 'security-plus':
        if (prompt.isEmpty) {
          prompt =
              'Ask me one Security+ practice question. Question only, no answer.';
        }
      case 'stack':
        if (prompt.isEmpty) {
          prompt =
              'In one sentence, what should I check first on my Bitcoin stack?';
        }
    }
    if (prompt.isEmpty && mode != 'vision') {
      await _watch.error(id, 'bad_message', 'Ask prompt was empty.');
      return;
    }
    Future<void> run() => _runWatchAsk(id, via, prompt, mode);
    if (_busy) {
      await _watch.ack(id, 'queued');
      _pendingWatchAsk = run;
      return;
    }
    await run();
  }

  Future<void> _runWatchAsk(
      String id, String via, String prompt, String mode) async {
    _activeWatchAskId = id;
    // Reachable asks were acked (thinking) by Swift's reply handler;
    // queued asks get their ack here.
    if (via == 'userInfo') await _watch.ack(id, 'thinking');
    final relay = WatchTokenRelay(bridge: _watch, targetId: id);
    void onAnswer(HaloAnswer res) {
      relay.close();
      unawaited(_watch.send('answer', {
        'target_id': id,
        'answer': res.answer,
        'display_text': res.displayText,
        'model': res.model,
        'latency_ms': res.latencyMs,
        if (res.ttftMs > 0) 'ttft_ms': res.ttftMs,
        'request_id': res.requestId,
      }));
    }

    void onError(String code, String message) {
      relay.close();
      unawaited(_watch.error(id, code, message));
    }

    try {
      if (mode == 'vision') {
        await _photoAsk(
          promptOverride: prompt,
          onTokenDelta: relay.add,
          onAnswer: onAnswer,
          onAskError: onError,
        );
      } else {
        await _ask(
          prompt: prompt,
          mode: mode,
          onTokenDelta: relay.add,
          onAnswer: onAnswer,
          onAskError: onError,
        );
      }
    } finally {
      relay.close();
      if (_activeWatchAskId == id) _activeWatchAskId = null;
      final pending = _pendingWatchAsk;
      _pendingWatchAsk = null;
      if (pending != null) unawaited(pending());
    }
  }

  Future<void> _sendWatchStatus() async {
    var gatewayReachable = false;
    var model = '';
    if (_urlCtrl.text.trim().isNotEmpty) {
      try {
        final status = await _client().status();
        gatewayReachable = true;
        final upstream = status['upstream'];
        if (upstream is Map && upstream['models'] is List) {
          final models = upstream['models'] as List;
          if (models.isNotEmpty) model = models.first.toString();
        }
      } catch (_) {
        gatewayReachable = false;
      }
    }
    await _watch.status({
      'halo_connected': currentState == ApplicationState.running,
      'gateway_reachable': gatewayReachable,
      'model': model,
      'halo_battery_pct': -1,
    });
  }

  String _friendlyError(Object e) {
    final s = e.toString();
    if (s.contains('SocketException') || s.contains('TimeoutException')) {
      return 'Cannot reach the Acer gateway. Is Tailscale on, the Acer '
          'awake, and the gateway running? ($s)';
    }
    return s;
  }

  void _setError(String message) {
    if (mounted) setState(() => _error = message);
  }

  // ---- photo / paging / HUD ----------------------------------------------

  Future<void> _photoAsk({
    String? promptOverride,
    void Function(String delta)? onTokenDelta,
    void Function(HaloAnswer answer)? onAnswer,
    void Function(String code, String message)? onAskError,
  }) async {
    if (_busy) return;
    if (frame == null || currentState != ApplicationState.running) {
      _setError('Halo is not connected/running yet.');
      onAskError?.call(
          'halo_disconnected', 'Halo glasses are not connected to iPhone.');
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    await _showHud('Jarvis looking...');
    try {
      final (imageData, _) = await capture();
      if (!mounted) return;
      setState(() => _lastPhoto = imageData);
    } catch (e) {
      _setError('Photo capture failed: $e');
      onAskError?.call('internal', 'Photo capture failed: $e');
      await _showHud('Camera error');
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (mounted) setState(() => _busy = false);
    await _ask(
      prompt: promptOverride ?? _visionPromptCtrl.text.trim(),
      mode: 'vision',
      imageBytes: _lastPhoto,
      onTokenDelta: onTokenDelta,
      onAnswer: onAnswer,
      onAskError: onAskError,
    );
  }

  Future<void> _page({required bool forward}) async {
    final moved = forward ? _pager.next() : _pager.previous();
    if (moved) await _showHud(_pager.currentPageText());
  }

  Future<void> _showHud(String text) async {
    if (frame == null) return;
    try {
      await frame!.sendMessage(0x0a, TxPlainText(text: text).pack());
    } catch (e) {
      _log.warning('HUD send failed: $e');
    }
  }

  // ---- phone voice input ---------------------------------------------------
  // Phone microphone (speech_to_text), NOT the Halo mic. Halo LC3 duplex
  // exists in the SDK realtime_openai example but is not wired here; see docs.

  Future<void> _toggleListening() async {
    if (!_speechReady) {
      _setError('Speech recognition unavailable or permission denied.');
      return;
    }
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    setState(() => _listening = true);
    await _speech.listen(
      onResult: (result) {
        _askCtrl.text = result.recognizedWords;
        if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
          if (mounted) setState(() => _listening = false);
          _ask(prompt: result.recognizedWords.trim(), mode: 'voice');
        }
      },
    );
  }

  // ---- UI ------------------------------------------------------------------

  @override

  // ---- UI: iPhone-first, iPad-universal -----------------------------------
  // Narrow (iPhone portrait): single scrolling column.
  // Wide (iPad, iPhone landscape/Pro Max landscape): two panes —
  // controls+settings left, answer/photo right — so streaming text and
  // the captured photo stay visible while asking again.

  List<Widget> _statusAndAskWidgets(bool connected) => [
        Card(
          child: ListTile(
            leading: Icon(
              connected
                  ? Icons.bluetooth_connected
                  : Icons.bluetooth_disabled,
              color: connected ? Colors.greenAccent : Colors.redAccent,
            ),
            title: Text('Halo: ${currentState.name}'),
            subtitle: Text(_gatewayStatus),
            trailing: _busy
                ? const CircularProgressIndicator()
                : const Icon(Icons.circle, size: 12),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _askCtrl,
          decoration: const InputDecoration(
            labelText: 'Ask Jarvis (text)',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) _ask(prompt: v.trim(), mode: 'text');
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () {
                      final v = _askCtrl.text.trim();
                      if (v.isNotEmpty) _ask(prompt: v, mode: 'text');
                    },
              icon: const Icon(Icons.send),
              label: const Text('Ask'),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _toggleListening,
              icon: Icon(_listening ? Icons.mic_off : Icons.mic),
              label: Text(_listening ? 'Stop listening' : 'Voice ask'),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _photoAsk,
              icon: const Icon(Icons.camera_alt),
              label: const Text('Photo ask'),
            ),
            if (_busy)
              FilledButton.icon(
                onPressed: _cancelAsk,
                icon: const Icon(Icons.cancel),
                label: const Text('Cancel'),
              ),
            OutlinedButton.icon(
              onPressed: () => _tts.stop(),
              icon: const Icon(Icons.volume_off),
              label: const Text('Stop speech'),
            ),
            OutlinedButton.icon(
              onPressed: _openTools,
              icon: const Icon(Icons.build),
              label: const Text('100 Tools'),
            ),
          ],
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            color: Colors.red.shade900,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_error),
            ),
          ),
        ],
      ];

  List<Widget> _answerWidgets() => [
        if (_lastPhoto != null) ...[
          Image.memory(_lastPhoto!, height: 220, fit: BoxFit.contain),
          const SizedBox(height: 12),
        ],
        const Text('Answer',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        if (_answer.isEmpty)
          const Text(
            'Answers stream here token by token. Speech starts on the '
            'first clause, then sentences.',
            style: TextStyle(color: Colors.grey),
          )
        else
          SelectableText(_answer),
        if (_meta.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(_meta, style: const TextStyle(color: Colors.grey)),
        ],
        Row(
          children: [
            TextButton(
              onPressed: () => _page(forward: false),
              child: const Text('HUD prev'),
            ),
            TextButton(
              onPressed: () => _page(forward: true),
              child: const Text('HUD next'),
            ),
          ],
        ),
      ];

  List<Widget> _settingsWidgets() => [
        const Divider(height: 32),
        const Text('Settings',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        TextField(
          controller: _urlCtrl,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Gateway base URL (Tailscale)',
            hintText: 'https://your-machine.your-tailnet.ts.net:8443',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _tokenCtrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Bridge token (stored in keychain/keystore)',
            helperText: 'Filled automatically by pairing below; '
                'manual entry remains as fallback.',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Pair with Acer gateway',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text(
          'Enter the single-use pairing code shown on the Acer. '
          'Pairing closes after one success until the gateway restarts.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _pairCodeCtrl,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _pair(),
                decoration: const InputDecoration(
                  labelText: 'Pairing code',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _pairing ? null : _pair,
              child: Text(_pairing ? 'Pairing...' : 'Pair'),
            ),
          ],
        ),
        if (_pairStatus.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            _pairStatus,
            style: TextStyle(
              color: _pairSucceeded == true
                  ? Colors.greenAccent
                  : _pairSucceeded == false
                      ? Colors.redAccent
                      : Colors.grey,
            ),
          ),
        ],
        const SizedBox(height: 8),
        TextField(
          controller: _systemPromptCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'System prompt (text/voice asks)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _visionPromptCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Vision prompt (photo ask)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            FilledButton(
              onPressed: () async {
                await _saveSettings();
                unawaited(_client().warmUp());
              },
              child: const Text('Save settings'),
            ),
            OutlinedButton(
              onPressed: _checkGateway,
              child: const Text('Check gateway'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'Halo controls: long-click = photo ask, single click = next HUD '
          'page, double click = previous page. Voice ask uses the phone '
          'microphone. Keep Tailscale connected on this device.',
          style: TextStyle(color: Colors.grey),
        ),
      ];

  void _openTools() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ToolsScreen(
          onPick: (prompt) {
            _askCtrl.text = prompt;
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final connected = currentState == ApplicationState.running ||
        currentState == ApplicationState.ready ||
        currentState == ApplicationState.connected;
    return MaterialApp(
      title: 'Jarvis Halo Bridge',
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Jarvis Halo Bridge'),
          actions: [getBatteryWidget()],
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            if (!wide) {
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ..._statusAndAskWidgets(connected),
                  const SizedBox(height: 12),
                  ..._answerWidgets(),
                  ..._settingsWidgets(),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      ..._statusAndAskWidgets(connected),
                      ..._settingsWidgets(),
                    ],
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  flex: 6,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      ..._answerWidgets(),
                      const SizedBox(height: 16),
                      ToolsConsolePanel(onOpen: _openTools),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        persistentFooterButtons: getFooterButtonsWidget(),
      ),
    );
  }
}
