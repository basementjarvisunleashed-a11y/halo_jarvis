import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Capture-size policy: speed is the law, pixels are fat.
///
/// - [general]: 480x360 JPEG q60 — enough for "what am I looking at",
///   roughly half the BLE transfer of a 640x480 q72 frame.
/// - [reaOcr]: 640x480 JPEG q60 — full sensor width for REA/OCR detail,
///   still leaner than q72.
enum CapturePolicy {
  general(maxWidth: 480, maxHeight: 360, quality: 60, maxBytes: 64 * 1024),
  reaOcr(maxWidth: 640, maxHeight: 480, quality: 60, maxBytes: 96 * 1024);

  const CapturePolicy({
    required this.maxWidth,
    required this.maxHeight,
    required this.quality,
    required this.maxBytes,
  });

  final int maxWidth;
  final int maxHeight;
  final int quality;
  final int maxBytes;
}

/// Shrinks a Halo photo to [policy] before base64/upload.
///
/// Fast path pays no decode: a cheap JPEG SOF dimension sniff plus byte
/// size decides. Frames already inside the policy return untouched.
/// Oversized frames decode in an isolate via [compute], downscale, and
/// re-encode at policy quality. Any failure returns the original bytes:
/// a larger upload beats a failed ask.
Future<Uint8List> optimizeImageForUpload(
  Uint8List bytes, {
  CapturePolicy policy = CapturePolicy.general,
  // Legacy knobs kept for existing callers; policy wins when smaller.
  int maxWidth = 1024,
  int maxBytes = 512 * 1024,
}) async {
  final targetWidth = policy.maxWidth < maxWidth ? policy.maxWidth : maxWidth;
  final targetBytes = policy.maxBytes < maxBytes ? policy.maxBytes : maxBytes;
  final dims = sniffJpegDimensions(bytes);
  final withinDims = dims == null ||
      (dims.$1 <= targetWidth && dims.$2 <= policy.maxHeight);
  if (withinDims && bytes.length <= targetBytes) return bytes;
  try {
    final optimized = await compute(
      _downscaleJpeg,
      _DownscaleRequest(bytes, targetWidth, policy.quality),
    );
    return optimized.length < bytes.length ? optimized : bytes;
  } catch (_) {
    return bytes;
  }
}

/// Reads (width, height) from a JPEG SOF0/SOF2 marker without decoding.
/// Returns null for non-JPEG or truncated data.
(int, int)? sniffJpegDimensions(Uint8List b) {
  if (b.length < 4 || b[0] != 0xFF || b[1] != 0xD8) return null;
  var i = 2;
  while (i + 9 < b.length) {
    if (b[i] != 0xFF) return null;
    final marker = b[i + 1];
    if (marker == 0xC0 || marker == 0xC2) {
      final height = (b[i + 5] << 8) | b[i + 6];
      final width = (b[i + 7] << 8) | b[i + 8];
      return (width, height);
    }
    final segLen = (b[i + 2] << 8) | b[i + 3];
    if (segLen < 2) return null;
    i += 2 + segLen;
  }
  return null;
}

class _DownscaleRequest {
  const _DownscaleRequest(this.bytes, this.maxWidth, this.quality);
  final Uint8List bytes;
  final int maxWidth;
  final int quality;
}

Uint8List _downscaleJpeg(_DownscaleRequest request) {
  final decoded = img.decodeImage(request.bytes);
  if (decoded == null) return request.bytes;
  final resized = decoded.width > request.maxWidth
      ? img.copyResize(decoded, width: request.maxWidth)
      : decoded;
  return Uint8List.fromList(img.encodeJpg(resized, quality: request.quality));
}
