import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';

/// Dart side of protocol/watch-connectivity.md v1.
///
/// Transport only: envelopes in/out over the native WCSession handler
/// (ios/Runner/WatchConnectivityHandler.swift). Ask routing, streaming,
/// and HUD/TTS live in main.dart; this class builds/parses envelopes and
/// throttles token relay to the watch (max one message per 80 ms,
/// coalescing deltas, seq starting at 1).
class WatchBridge {
  WatchBridge({
    MethodChannel? methods,
    EventChannel? events,
  })  : _methods = methods ?? const MethodChannel('halo_jarvis/watch'),
        _events = events ?? const EventChannel('halo_jarvis/watch_events');

  final MethodChannel _methods;
  final EventChannel _events;
  final _random = Random.secure();

  static const supportedVersion = 1;

  String _newId() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int start, int end) =>
        bytes.sublist(start, end).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  Map<String, dynamic> envelope(String type, Map<String, dynamic> payload) => {
        'v': supportedVersion,
        'type': type,
        'id': _newId(),
        'ts': DateTime.now().millisecondsSinceEpoch / 1000.0,
        'payload': payload,
      };

  /// Incoming watch envelopes (ask/status_request/cancel/ping) plus
  /// `_session` meta events from the native handler. Unknown types are
  /// passed through; the router ignores them per contract.
  Stream<Map<String, dynamic>> get incoming => _events
      .receiveBroadcastStream()
      .map((event) => Map<String, dynamic>.from(event as Map));

  Future<Map<String, dynamic>> activate() async {
    try {
      final state = await _methods.invokeMapMethod<String, dynamic>('activate');
      return state ?? {};
    } on MissingPluginException {
      // Android / iPad without watch handler / tests: watch is optional.
      return {'supported': false, 'activated': false, 'reachable': false};
    } on PlatformException {
      return {'supported': false, 'activated': false, 'reachable': false};
    }
  }

  /// Sends one envelope. Returns native transport used:
  /// "message" | "userInfo" (queued) | "not_activated" | "unavailable".
  Future<String> send(String type, Map<String, dynamic> payload) async {
    try {
      return await _methods.invokeMethod<String>(
            'send',
            envelope(type, payload),
          ) ??
          'unavailable';
    } on MissingPluginException {
      return 'unavailable';
    } on PlatformException {
      return 'unavailable';
    }
  }

  Future<void> updateContext(Map<String, dynamic> statusPayload) async {
    try {
      await _methods.invokeMethod<void>(
        'updateContext',
        envelope('status', statusPayload),
      );
    } on MissingPluginException {
      // No watch handler on this platform; status snapshot is optional.
    } on PlatformException {
      // Best effort; the next status change retries.
    }
  }

  Future<void> ack(String targetId, String state) =>
      send('ack', {'target_id': targetId, 'state': state});

  Future<void> error(String targetId, String code, String message) => send(
        'error',
        {'target_id': targetId, 'code': code, 'message': message},
      );

  Future<void> status(Map<String, dynamic> payload) async {
    await send('status', payload);
    await updateContext(payload);
  }
}

/// Coalesces streamed token deltas for the watch: at most one `token`
/// message per [interval] (80 ms, epic-speed calibration), seq from 1 upward.
/// Call [flush] before sending the final answer so no delta is lost.
class WatchTokenRelay {
  WatchTokenRelay({
    required this.bridge,
    required this.targetId,
    this.interval = const Duration(milliseconds: 80),
  });

  final WatchBridge bridge;
  final String targetId;
  final Duration interval;

  String _pending = '';
  int _seq = 0;
  Timer? _timer;
  bool _closed = false;

  void add(String delta) {
    if (_closed || delta.isEmpty) return;
    _pending += delta;
    _timer ??= Timer(interval, flush);
  }

  void flush() {
    _timer?.cancel();
    _timer = null;
    if (_pending.isEmpty) return;
    final delta = _pending;
    _pending = '';
    _seq++;
    unawaited(bridge.send('token', {
      'target_id': targetId,
      'seq': _seq,
      'text_delta': delta,
    }));
  }

  void close() {
    flush();
    _closed = true;
  }
}
