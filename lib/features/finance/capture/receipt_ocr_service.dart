import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// What OCR returned: the raw lines and how sure the engine was overall.
class ReceiptOcrResult {
  const ReceiptOcrResult({required this.text, required this.confidence});

  final String text;

  /// Mean line confidence in 0..1, or 0 when the engine reported none.
  final double confidence;
}

/// Thin, platform-guarded wrapper around the on-device PaddleOCR PP-OCRv6
/// engine hosted by the Android app. The models ship in the APK, so no
/// download is needed and the call works offline. On anything but Android this
/// returns null and the capture screen falls back to manual typing.
class ReceiptOcrService {
  ReceiptOcrService({MethodChannel? channel, this.supportedOverride}) : _channel = channel ?? _defaultChannel;

  static const MethodChannel _defaultChannel = MethodChannel('sundial/receipt_ocr');

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  /// Test seam: lets host tests exercise the channel without an Android host.
  final bool? supportedOverride;

  final MethodChannel _channel;

  bool get _supported => supportedOverride ?? isSupported;

  Future<ReceiptOcrResult?> recognize(File image) async {
    if (!_supported) return null;
    final payload = await _channel.invokeMapMethod<String, dynamic>('read', {'path': image.path});
    if (payload == null) return null;
    final text = payload['text'];
    final confidence = payload['confidence'];
    return ReceiptOcrResult(
      text: text is String ? text : '',
      confidence: confidence is num ? confidence.toDouble() : 0,
    );
  }
}
