import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Shrinks a Halo photo before base64/upload when it is larger than the
/// vision model needs. Halo captures are 640px JPEGs (usually tens of KB),
/// so the common case returns the original bytes untouched and pays no
/// decode cost. Only oversized frames are decoded (in an isolate via
/// [compute], so the UI/HUD path never janks), downscaled to [maxWidth],
/// and re-encoded as JPEG quality 72.
///
/// Returns the original bytes on any decode/encode failure: a slightly
/// larger upload beats a failed ask.
Future<Uint8List> optimizeImageForUpload(
  Uint8List bytes, {
  int maxWidth = 1024,
  int maxBytes = 512 * 1024,
}) async {
  if (bytes.length <= maxBytes) {
    // Cheap dimension sniff would need a decode; Halo frames are 640px,
    // so byte size is the practical gate.
    return bytes;
  }
  try {
    final optimized = await compute(
      _downscaleJpeg,
      _DownscaleRequest(bytes, maxWidth),
    );
    return optimized.length < bytes.length ? optimized : bytes;
  } catch (_) {
    return bytes;
  }
}

class _DownscaleRequest {
  const _DownscaleRequest(this.bytes, this.maxWidth);
  final Uint8List bytes;
  final int maxWidth;
}

Uint8List _downscaleJpeg(_DownscaleRequest request) {
  final decoded = img.decodeImage(request.bytes);
  if (decoded == null) return request.bytes;
  final resized = decoded.width > request.maxWidth
      ? img.copyResize(decoded, width: request.maxWidth)
      : decoded;
  return Uint8List.fromList(img.encodeJpg(resized, quality: 72));
}
