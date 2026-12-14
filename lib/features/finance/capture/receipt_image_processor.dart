import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Turns a phone photo into something OCR reads reliably.
///
/// Thermal receipts are low-contrast, skewed and far larger than OCR needs.
/// This bakes the EXIF rotation, caps the long edge, greyscales, stretches the
/// levels and adds a little contrast, then re-encodes as JPEG. It is pure and
/// deterministic so its tests need no camera.
Uint8List prepareReceiptImage(Uint8List bytes, {int maxEdge = 2000}) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    // The decoder throws on some junk inputs instead of returning null; the
    // caller only cares that these bytes are not an image.
    decoded = null;
  }
  if (decoded == null) throw const FormatException('Not an image');
  var image = img.bakeOrientation(decoded);

  final longest = math.max(image.width, image.height);
  if (longest > maxEdge) {
    final scale = maxEdge / longest;
    image = img.copyResize(
      image,
      width: math.max(1, (image.width * scale).round()),
      height: math.max(1, (image.height * scale).round()),
      interpolation: img.Interpolation.average,
    );
  }

  var processed = img.grayscale(image);
  processed = img.normalize(processed, min: 0, max: 255);
  processed = img.adjustColor(processed, contrast: 1.2);
  return img.encodeJpg(processed, quality: 85);
}

/// Re-encodes a receipt photo for storage: bakes EXIF orientation, caps the
/// long edge at [maxEdge] and encodes a colour JPEG (quality 85). The stored
/// copy keeps the colours the user photographed while staying inside the media
/// store's dimension and byte limits (docs/finance §7).
Uint8List prepareReceiptForStorage(Uint8List bytes, {int maxEdge = 2048}) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null) throw const FormatException('Not an image');
  var image = img.bakeOrientation(decoded);
  final longest = math.max(image.width, image.height);
  if (longest > maxEdge) {
    final scale = maxEdge / longest;
    image = img.copyResize(
      image,
      width: math.max(1, (image.width * scale).round()),
      height: math.max(1, (image.height * scale).round()),
      interpolation: img.Interpolation.average,
    );
  }
  return img.encodeJpg(image, quality: 85);
}
