import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// What OCR returned: the raw lines and how sure the engine was overall.
class ReceiptOcrResult {
  const ReceiptOcrResult({required this.text, required this.confidence});

  final String text;

  /// Mean line confidence in 0..1, or 0 when the engine reported none.
  final double confidence;
}

/// Thin, platform-guarded wrapper around ML Kit's bundled Latin recognizer.
///
/// The bundled artifact carries the model in the APK, so no Play Services
/// download is needed and the call works offline. On anything but Android this
/// returns null and the capture screen falls back to manual typing.
class ReceiptOcrService {
  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  Future<ReceiptOcrResult?> recognize(File image) async {
    if (!isSupported) return null;
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(InputImage.fromFile(image));
      final buffer = StringBuffer();
      var sum = 0.0;
      var count = 0;
      for (final block in recognized.blocks) {
        for (final line in block.lines) {
          buffer.writeln(line.text);
          final confidence = line.confidence;
          if (confidence != null) {
            sum += confidence;
            count++;
          }
        }
      }
      return ReceiptOcrResult(
        text: buffer.toString().trim(),
        confidence: count == 0 ? 0 : sum / count,
      );
    } finally {
      await recognizer.close();
    }
  }
}
